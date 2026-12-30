import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

// ============================================================
//  EXPORTS — keep all booking-related screens in one file
// ============================================================
//   MyBookingsScreen            → tenant's booking list
//   BookingFormScreen           → multi-step booking form
//   BookingConfirmationScreen   → review + proceed to payment
//   PaymentScreen               → escrow payment (creates booking)
//   BookingDetailScreen         → full detail view
// ============================================================
//
//  NEW FLOW:
//  1. Tenant fills form → reviews → clicks "Proceed to Payment"
//  2. PaymentScreen collects payment → held in ESCROW
//  3. Booking document created with paymentStatus: 'held_in_escrow'
//  4. Landlord ACCEPTS → funds released to landlord
//  5. Landlord REJECTS → funds refunded to tenant
// ============================================================

// ╔══════════════════════════════════════════════════════════╗
// ║               SHARED HELPER WIDGETS                      ║
// ╚══════════════════════════════════════════════════════════╝

class _FieldLabel extends StatelessWidget {
  final String label;
  const _FieldLabel({required this.label});
  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerLeft,
        child: Text(label,
            style: const TextStyle(
                fontSize: 13, fontWeight: FontWeight.w600, color: Colors.grey)),
      );
}

class _SectionTitle extends StatelessWidget {
  final String title;
  const _SectionTitle({required this.title});
  @override
  Widget build(BuildContext context) => Text(title,
      style: const TextStyle(
          fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87));
}

class _InfoCard extends StatelessWidget {
  final Widget child;
  const _InfoCard({required this.child});
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
                color: Colors.grey.shade200,
                blurRadius: 8,
                offset: const Offset(0, 4))
          ],
        ),
        child: child,
      );
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _DetailRow(
      {required this.icon, required this.label, required this.value});
  @override
  Widget build(BuildContext context) => Row(children: [
        Icon(icon, size: 16, color: Colors.deepPurple),
        const SizedBox(width: 10),
        Text('$label: ',
            style: TextStyle(
                fontSize: 13,
                color: Colors.grey.shade600,
                fontWeight: FontWeight.w500)),
        Expanded(
            child: Text(value.isEmpty ? 'Not set' : value,
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87),
                overflow: TextOverflow.ellipsis)),
      ]);
}

class _PriceRow extends StatelessWidget {
  final String label;
  final String value;
  final bool isBold;
  const _PriceRow(
      {required this.label, required this.value, required this.isBold});
  @override
  Widget build(BuildContext context) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: isBold ? 15 : 13,
                  fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
                  color: isBold ? Colors.black87 : Colors.grey)),
          Text(value,
              style: TextStyle(
                  fontSize: isBold ? 16 : 13,
                  fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
                  color: isBold ? Colors.deepPurple : Colors.black87)),
        ],
      );
}

class _ReviewSection extends StatelessWidget {
  final String title;
  const _ReviewSection({required this.title});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(title,
            style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Colors.deepPurple)),
      );
}

class _ReviewRow extends StatelessWidget {
  final String label;
  final String value;
  const _ReviewRow({required this.label, required this.value});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
                width: 110,
                child: Text(label,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade600))),
            Expanded(
                child: Text(value.isEmpty ? 'Not set' : value,
                    style:
                        const TextStyle(fontSize: 13, color: Colors.black87))),
          ],
        ),
      );
}

// ╔══════════════════════════════════════════════════════════╗
// ║                  MY BOOKINGS SCREEN                      ║
// ╚══════════════════════════════════════════════════════════╝

class MyBookingsScreen extends StatefulWidget {
  const MyBookingsScreen({Key? key}) : super(key: key);
  @override
  State<MyBookingsScreen> createState() => _MyBookingsScreenState();
}

class _MyBookingsScreenState extends State<MyBookingsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final String tenantId = FirebaseAuth.instance.currentUser!.uid;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return Colors.orange;
      case 'accepted':
        return Colors.green;
      case 'rejected':
        return Colors.red;
      case 'cancelled':
        return Colors.grey;
      default:
        return Colors.grey;
    }
  }

  IconData _getStatusIcon(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return Icons.pending_outlined;
      case 'accepted':
        return Icons.check_circle_outline;
      case 'rejected':
        return Icons.cancel_outlined;
      case 'cancelled':
        return Icons.do_not_disturb_outlined;
      default:
        return Icons.help_outline;
    }
  }

  Stream<QuerySnapshot> get _allBookingsStream => FirebaseFirestore.instance
      .collection('bookings')
      .where('tenantId', isEqualTo: tenantId)
      .snapshots();

  Stream<List<QueryDocumentSnapshot>> _getFilteredStream(String status) =>
      _allBookingsStream.map((s) => status == 'All'
          ? s.docs
          : s.docs.where((d) {
              final ds =
                  ((d.data() as Map)['status'] ?? '').toString().toLowerCase();
              return ds == status.toLowerCase();
            }).toList());

  Stream<int> _getCountStream(String status) =>
      _allBookingsStream.map((s) => status == 'All'
          ? s.docs.length
          : s.docs
              .where((d) =>
                  ((d.data() as Map)['status'] ?? '')
                      .toString()
                      .toLowerCase() ==
                  status.toLowerCase())
              .length);

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.grey.shade100,
        appBar: AppBar(
          title: const Text('My Bookings',
              style: TextStyle(fontWeight: FontWeight.bold)),
          backgroundColor: Colors.deepPurple,
          foregroundColor: Colors.white,
          elevation: 0,
          bottom: TabBar(
            controller: _tabController,
            indicatorColor: Colors.white,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white60,
            isScrollable: true,
            tabs: [
              _TabWithBadge(
                  label: 'All',
                  countStream: _getCountStream('All'),
                  badgeColor: Colors.white),
              _TabWithBadge(
                  label: 'Pending',
                  countStream: _getCountStream('pending'),
                  badgeColor: Colors.orange),
              _TabWithBadge(
                  label: 'Accepted',
                  countStream: _getCountStream('accepted'),
                  badgeColor: Colors.green),
              _TabWithBadge(
                  label: 'Rejected',
                  countStream: _getCountStream('rejected'),
                  badgeColor: Colors.red),
            ],
          ),
        ),
        body: Column(children: [
          Container(
            color: Colors.deepPurple,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Row(children: [
              _SummaryTile(
                  label: 'Total',
                  color: Colors.white,
                  countStream: _getCountStream('All')),
              const SizedBox(width: 8),
              _SummaryTile(
                  label: 'Pending',
                  color: Colors.orange,
                  countStream: _getCountStream('pending')),
              const SizedBox(width: 8),
              _SummaryTile(
                  label: 'Accepted',
                  color: Colors.greenAccent,
                  countStream: _getCountStream('accepted')),
              const SizedBox(width: 8),
              _SummaryTile(
                  label: 'Rejected',
                  color: Colors.redAccent,
                  countStream: _getCountStream('rejected')),
            ]),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _BookingsList(
                    stream: _getFilteredStream('All'),
                    getStatusColor: _getStatusColor,
                    getStatusIcon: _getStatusIcon,
                    emptyMessage: 'No bookings yet',
                    emptySubMessage: 'Your booking requests will appear here'),
                _BookingsList(
                    stream: _getFilteredStream('pending'),
                    getStatusColor: _getStatusColor,
                    getStatusIcon: _getStatusIcon,
                    emptyMessage: 'No pending bookings',
                    emptySubMessage: 'You have no pending booking requests'),
                _BookingsList(
                    stream: _getFilteredStream('accepted'),
                    getStatusColor: _getStatusColor,
                    getStatusIcon: _getStatusIcon,
                    emptyMessage: 'No accepted bookings',
                    emptySubMessage: 'Your accepted bookings will appear here'),
                _BookingsList(
                    stream: _getFilteredStream('rejected'),
                    getStatusColor: _getStatusColor,
                    getStatusIcon: _getStatusIcon,
                    emptyMessage: 'No rejected bookings',
                    emptySubMessage: 'Your rejected bookings will appear here'),
              ],
            ),
          ),
        ]),
      );
}

class _SummaryTile extends StatelessWidget {
  final String label;
  final Color color;
  final Stream<int> countStream;
  const _SummaryTile(
      {required this.label, required this.color, required this.countStream});
  @override
  Widget build(BuildContext context) => Expanded(
        child: StreamBuilder<int>(
          stream: countStream,
          builder: (_, snap) => Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.15),
                borderRadius: BorderRadius.circular(12)),
            child: Column(children: [
              Text('${snap.data ?? 0}',
                  style: TextStyle(
                      fontSize: 22, fontWeight: FontWeight.bold, color: color)),
              Text(label,
                  style: const TextStyle(fontSize: 10, color: Colors.white70),
                  textAlign: TextAlign.center),
            ]),
          ),
        ),
      );
}

class _TabWithBadge extends StatelessWidget {
  final String label;
  final Stream<int> countStream;
  final Color badgeColor;
  const _TabWithBadge(
      {required this.label,
      required this.countStream,
      required this.badgeColor});
  @override
  Widget build(BuildContext context) => StreamBuilder<int>(
        stream: countStream,
        builder: (_, snap) {
          final count = snap.data ?? 0;
          return Tab(
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(label),
              if (count > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                      color: badgeColor,
                      borderRadius: BorderRadius.circular(10)),
                  child: Text('$count',
                      style: TextStyle(
                          fontSize: 10,
                          color: badgeColor == Colors.white
                              ? Colors.deepPurple
                              : Colors.white,
                          fontWeight: FontWeight.bold)),
                ),
              ],
            ]),
          );
        },
      );
}

class _BookingsList extends StatelessWidget {
  final Stream<List<QueryDocumentSnapshot>> stream;
  final Color Function(String) getStatusColor;
  final IconData Function(String) getStatusIcon;
  final String emptyMessage;
  final String emptySubMessage;
  const _BookingsList({
    required this.stream,
    required this.getStatusColor,
    required this.getStatusIcon,
    required this.emptyMessage,
    required this.emptySubMessage,
  });
  @override
  Widget build(BuildContext context) =>
      StreamBuilder<List<QueryDocumentSnapshot>>(
        stream: stream,
        builder: (_, snap) {
          if (snap.connectionState == ConnectionState.waiting ||
              snap.connectionState == ConnectionState.none) {
            return const Center(
                child: CircularProgressIndicator(color: Colors.deepPurple));
          }
          if (snap.hasError) {
            return Center(
                child: Text('Error: ${snap.error}',
                    style: const TextStyle(color: Colors.red)));
          }
          final docs = snap.data ?? [];
          if (docs.isEmpty) {
            return Center(
              child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.bookmark_outline,
                        size: 80, color: Colors.grey.shade300),
                    const SizedBox(height: 16),
                    Text(emptyMessage,
                        style: TextStyle(
                            fontSize: 18,
                            color: Colors.grey.shade500,
                            fontWeight: FontWeight.w500)),
                    const SizedBox(height: 8),
                    Text(emptySubMessage,
                        style: TextStyle(
                            fontSize: 13, color: Colors.grey.shade400),
                        textAlign: TextAlign.center),
                  ]),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: docs.length,
            itemBuilder: (_, i) {
              final doc = docs[i];
              return _BookingCard(
                bookingId: doc.id,
                data: doc.data() as Map<String, dynamic>,
                getStatusColor: getStatusColor,
                getStatusIcon: getStatusIcon,
              );
            },
          );
        },
      );
}

class _BookingCard extends StatelessWidget {
  final String bookingId;
  final Map<String, dynamic> data;
  final Color Function(String) getStatusColor;
  final IconData Function(String) getStatusIcon;
  const _BookingCard(
      {required this.bookingId,
      required this.data,
      required this.getStatusColor,
      required this.getStatusIcon});

  @override
  Widget build(BuildContext context) {
    final propertyTitle = data['propertyTitle'] ?? 'Unknown Property';
    final propertyLocation = data['propertyLocation'] ?? '';
    final amount = data['amount'] ?? '0';
    final status = data['status'] ?? 'pending';
    final moveInDate = data['moveInDate'] ?? 'Not set';
    final paymentMethod = data['paymentMethod'] ?? 'Escrow';
    final stayDuration = data['stayDuration'] ?? '';
    final escrowStatus = data['escrowStatus'] ?? 'held_in_escrow';
    final createdAt = data['createdAt'] != null
        ? (data['createdAt'] as Timestamp).toDate()
        : DateTime.now();
    final statusColor = getStatusColor(status);

    String escrowLabel;
    Color escrowColor;
    switch (escrowStatus) {
      case 'released':
        escrowLabel = '✓ Released';
        escrowColor = Colors.green;
        break;
      case 'refunded':
        escrowLabel = '↩ Refunded';
        escrowColor = Colors.red;
        break;
      default:
        escrowLabel = '🔒 In Escrow';
        escrowColor = Colors.blue;
    }

    return GestureDetector(
      onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => BookingDetailScreen(bookingId: bookingId))),
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
                color: Colors.grey.shade200,
                blurRadius: 8,
                offset: const Offset(0, 4))
          ],
        ),
        child: Column(children: [
          Container(
              height: 4,
              decoration: BoxDecoration(
                  color: statusColor,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(16)))),
          Padding(
            padding: const EdgeInsets.all(14),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                      color: Colors.deepPurple.shade50,
                      borderRadius: BorderRadius.circular(12)),
                  child: const Icon(Icons.home_outlined,
                      color: Colors.deepPurple, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(propertyTitle,
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.bold),
                          overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 2),
                      Row(children: [
                        const Icon(Icons.location_on_outlined,
                            size: 12, color: Colors.grey),
                        const SizedBox(width: 4),
                        Expanded(
                            child: Text(propertyLocation,
                                style: const TextStyle(
                                    fontSize: 12, color: Colors.grey),
                                overflow: TextOverflow.ellipsis)),
                      ]),
                    ])),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                        color: statusColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: statusColor)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(getStatusIcon(status), size: 12, color: statusColor),
                      const SizedBox(width: 4),
                      Text(
                          status[0].toUpperCase() +
                              status.substring(1).toLowerCase(),
                          style: TextStyle(
                              fontSize: 11,
                              color: statusColor,
                              fontWeight: FontWeight.bold)),
                    ]),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                        color: escrowColor.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: escrowColor)),
                    child: Text(escrowLabel,
                        style: TextStyle(
                            fontSize: 10,
                            color: escrowColor,
                            fontWeight: FontWeight.bold)),
                  ),
                ]),
              ]),
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                    child: _DetailChip(
                        icon: Icons.account_balance_wallet_outlined,
                        label: 'Rs. $amount/mo',
                        color: Colors.deepPurple)),
                const SizedBox(width: 8),
                Expanded(
                    child: _DetailChip(
                        icon: Icons.calendar_today_outlined,
                        label: moveInDate,
                        color: Colors.teal)),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                    child: _DetailChip(
                        icon: Icons.payment_outlined,
                        label: paymentMethod,
                        color: Colors.orange)),
                const SizedBox(width: 8),
                if (stayDuration.isNotEmpty)
                  Expanded(
                      child: _DetailChip(
                          icon: Icons.timelapse_outlined,
                          label: stayDuration,
                          color: Colors.blue)),
              ]),
              const SizedBox(height: 12),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text(
                    'Booked on ${createdAt.day}/${createdAt.month}/${createdAt.year}',
                    style:
                        TextStyle(fontSize: 11, color: Colors.grey.shade400)),
                Row(children: [
                  Text('View Details',
                      style: TextStyle(
                          fontSize: 12,
                          color: Colors.deepPurple,
                          fontWeight: FontWeight.w600)),
                  const Icon(Icons.arrow_forward_ios,
                      size: 12, color: Colors.deepPurple),
                ]),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _DetailChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  const _DetailChip(
      {required this.icon, required this.label, required this.color});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
            color: color.withOpacity(0.08),
            borderRadius: BorderRadius.circular(10)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Expanded(
              child: Text(label,
                  style: TextStyle(
                      fontSize: 12, color: color, fontWeight: FontWeight.w600),
                  overflow: TextOverflow.ellipsis)),
        ]),
      );
}

// ╔══════════════════════════════════════════════════════════╗
// ║                  BOOKING FORM SCREEN                     ║
// ╚══════════════════════════════════════════════════════════╝

class BookingFormScreen extends StatefulWidget {
  final String propertyId;
  final Map<String, dynamic> propertyData;
  const BookingFormScreen(
      {Key? key, required this.propertyId, required this.propertyData})
      : super(key: key);
  @override
  State<BookingFormScreen> createState() => _BookingFormScreenState();
}

class _BookingFormScreenState extends State<BookingFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final String tenantId = FirebaseAuth.instance.currentUser!.uid;
  int _currentStep = 0;
  bool _isLoading = false;

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _occupationController = TextEditingController();
  final _cnicController = TextEditingController();
  final _addressController = TextEditingController();
  final _emergencyNameController = TextEditingController();
  final _emergencyPhoneController = TextEditingController();
  final _messageController = TextEditingController();
  final _moveInController = TextEditingController();

  String _selectedGender = 'Male';
  String _selectedOccupation = 'Student';
  String _selectedPaymentMethod = 'JazzCash';
  String _selectedStayDuration = '1 Month';
  DateTime? _selectedMoveInDate;
  bool _agreedToTerms = false;

  final Map<String, bool> _lifestyle = {
    'Non Smoker': false,
    'No Pets': false,
    'Early Sleeper': false,
    'Night Owl': false,
    'Vegetarian': false,
    'Gym Goer': false,
    'Works from Home': false,
    'Social': false,
    'Introvert': false,
    'Clean Freak': false,
  };

  @override
  void initState() {
    super.initState();
    _loadTenantData();
  }

  @override
  void dispose() {
    for (final c in [
      _nameController,
      _emailController,
      _phoneController,
      _occupationController,
      _cnicController,
      _addressController,
      _emergencyNameController,
      _emergencyPhoneController,
      _messageController,
      _moveInController
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _loadTenantData() async {
    setState(() => _isLoading = true);
    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(tenantId)
        .get();
    if (doc.exists) {
      final d = doc.data()!;
      setState(() {
        _nameController.text = d['name'] ?? '';
        _emailController.text = d['email'] ?? '';
        _phoneController.text = d['phone'] ?? '';
        _occupationController.text = d['occupation'] ?? '';
        _cnicController.text = d['cnic'] ?? '';
        _addressController.text = d['address'] ?? '';
      });
    }
    setState(() => _isLoading = false);
  }

  void _pickMoveInDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 1)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (ctx, child) => Theme(
          data: Theme.of(ctx).copyWith(
              colorScheme: const ColorScheme.light(primary: Colors.deepPurple)),
          child: child!),
    );
    if (picked != null) {
      setState(() {
        _selectedMoveInDate = picked;
        _moveInController.text = '${picked.day}/${picked.month}/${picked.year}';
      });
    }
  }

  void _proceedToConfirmation() {
    if (!_formKey.currentState!.validate()) {
      setState(() => _currentStep = 0);
      return;
    }
    if (_selectedMoveInDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Please select a move in date'),
          backgroundColor: Colors.red));
      setState(() => _currentStep = 1);
      return;
    }
    if (!_agreedToTerms) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Please agree to terms and conditions'),
          backgroundColor: Colors.red));
      setState(() => _currentStep = 2);
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => BookingConfirmationScreen(
                propertyId: widget.propertyId,
                propertyData: {
                  ...widget.propertyData,
                  'tenantName': _nameController.text.trim(),
                  'tenantEmail': _emailController.text.trim(),
                  'tenantPhone': _phoneController.text.trim(),
                  'tenantOccupation': _occupationController.text.trim(),
                  'tenantCnic': _cnicController.text.trim(),
                  'tenantAddress': _addressController.text.trim(),
                  'tenantGender': _selectedGender,
                  'tenantLifestyle': _lifestyle.entries
                      .where((e) => e.value)
                      .map((e) => e.key)
                      .join(', '),
                  'emergencyName': _emergencyNameController.text.trim(),
                  'emergencyPhone': _emergencyPhoneController.text.trim(),
                  'message': _messageController.text.trim(),
                  'moveInDate': _moveInController.text,
                  'moveInDateTimestamp': _selectedMoveInDate,
                  'paymentMethod': _selectedPaymentMethod,
                  'stayDuration': _selectedStayDuration,
                },
              )),
    );
  }

  InputDecoration _dec({required String hint, required IconData icon}) =>
      InputDecoration(
        hintText: hint,
        prefixIcon: Icon(icon, color: Colors.deepPurple),
        filled: true,
        fillColor: Colors.grey.shade100,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide.none),
        errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Colors.red)),
      );

  @override
  Widget build(BuildContext context) {
    final data = widget.propertyData;
    final title = data['title'] ?? 'No Title';
    final location = data['location'] ?? '';
    final price = data['price'] ?? '0';
    final images = List<String>.from(data['images'] ?? []);

    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: const Text('Booking Form',
            style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Colors.deepPurple))
          : Form(
              key: _formKey,
              child: Column(children: [
                Container(
                  color: Colors.deepPurple,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(12)),
                    child: Row(children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: images.isNotEmpty
                            ? Image.network(images[0],
                                width: 60, height: 60, fit: BoxFit.cover)
                            : Container(
                                width: 60,
                                height: 60,
                                color: Colors.deepPurple.shade200,
                                child: const Icon(Icons.home,
                                    color: Colors.white, size: 30)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text(title,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold),
                                overflow: TextOverflow.ellipsis),
                            Text(location,
                                style: const TextStyle(
                                    color: Colors.white70, fontSize: 12),
                                overflow: TextOverflow.ellipsis),
                          ])),
                      Text('Rs. $price/mo',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.bold)),
                    ]),
                  ),
                ),
                Expanded(
                  child: Stepper(
                    currentStep: _currentStep,
                    onStepTapped: (s) => setState(() => _currentStep = s),
                    onStepContinue: () {
                      if (_currentStep < 2)
                        setState(() => _currentStep++);
                      else
                        _proceedToConfirmation();
                    },
                    onStepCancel: () {
                      if (_currentStep > 0)
                        setState(() => _currentStep--);
                      else
                        Navigator.pop(context);
                    },
                    controlsBuilder: (ctx, details) => Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: Row(children: [
                        Expanded(
                            child: ElevatedButton(
                          onPressed: details.onStepContinue,
                          style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.deepPurple,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10))),
                          child: Text(
                              _currentStep == 2
                                  ? 'Review & Confirm'
                                  : 'Continue',
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold)),
                        )),
                        const SizedBox(width: 12),
                        Expanded(
                            child: OutlinedButton(
                          onPressed: details.onStepCancel,
                          style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.deepPurple,
                              side: const BorderSide(color: Colors.deepPurple),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10))),
                          child: Text(_currentStep == 0 ? 'Cancel' : 'Back'),
                        )),
                      ]),
                    ),
                    steps: [
                      Step(
                        title: const Text('Personal Info'),
                        isActive: _currentStep >= 0,
                        state: _currentStep > 0
                            ? StepState.complete
                            : StepState.indexed,
                        content: Column(children: [
                          _FieldLabel(label: 'Full Name'),
                          const SizedBox(height: 6),
                          TextFormField(
                              controller: _nameController,
                              decoration: _dec(
                                  hint: 'Enter your full name',
                                  icon: Icons.person_outline),
                              validator: (v) => v == null || v.isEmpty
                                  ? 'Name is required'
                                  : null),
                          const SizedBox(height: 14),
                          _FieldLabel(label: 'Email'),
                          const SizedBox(height: 6),
                          TextFormField(
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              decoration: _dec(
                                  hint: 'Enter your email',
                                  icon: Icons.email_outlined),
                              validator: (v) => v == null || v.isEmpty
                                  ? 'Email is required'
                                  : null),
                          const SizedBox(height: 14),
                          _FieldLabel(label: 'Phone Number'),
                          const SizedBox(height: 6),
                          TextFormField(
                              controller: _phoneController,
                              keyboardType: TextInputType.phone,
                              decoration: _dec(
                                  hint: 'Enter your phone',
                                  icon: Icons.phone_outlined),
                              validator: (v) => v == null || v.isEmpty
                                  ? 'Phone is required'
                                  : null),
                          const SizedBox(height: 14),
                          _FieldLabel(label: 'Gender'),
                          const SizedBox(height: 6),
                          DropdownButtonFormField<String>(
                              value: _selectedGender,
                              decoration: _dec(
                                  hint: 'Select gender',
                                  icon: Icons.people_outline),
                              items: ['Male', 'Female', 'Other']
                                  .map((g) => DropdownMenuItem(
                                      value: g, child: Text(g)))
                                  .toList(),
                              onChanged: (v) =>
                                  setState(() => _selectedGender = v!)),
                          const SizedBox(height: 14),
                          _FieldLabel(label: 'Occupation'),
                          const SizedBox(height: 6),
                          DropdownButtonFormField<String>(
                              value: _selectedOccupation,
                              decoration: _dec(
                                  hint: 'Select occupation',
                                  icon: Icons.work_outline),
                              items: [
                                'Student',
                                'Professional',
                              ]
                                  .map((o) => DropdownMenuItem(
                                      value: o, child: Text(o)))
                                  .toList(),
                              onChanged: (v) =>
                                  setState(() => _selectedOccupation = v!)),
                          const SizedBox(height: 14),
                          _FieldLabel(label: 'CNIC Number'),
                          const SizedBox(height: 6),
                          TextFormField(
                              controller: _cnicController,
                              keyboardType: TextInputType.number,
                              decoration: _dec(
                                  hint: 'XXXXX-XXXXXXX-X',
                                  icon: Icons.badge_outlined),
                              validator: (v) => v == null || v.isEmpty
                                  ? 'CNIC is required'
                                  : null),
                          const SizedBox(height: 14),
                          _FieldLabel(label: 'Current Address'),
                          const SizedBox(height: 6),
                          TextFormField(
                              controller: _addressController,
                              maxLines: 2,
                              decoration: _dec(
                                  hint: 'Enter your current address',
                                  icon: Icons.location_on_outlined)),
                          const SizedBox(height: 14),
                          _FieldLabel(label: 'Emergency Contact Name'),
                          const SizedBox(height: 6),
                          TextFormField(
                              controller: _emergencyNameController,
                              decoration: _dec(
                                  hint: 'Emergency contact name',
                                  icon: Icons.contact_emergency_outlined)),
                          const SizedBox(height: 14),
                          _FieldLabel(label: 'Emergency Contact Phone'),
                          const SizedBox(height: 6),
                          TextFormField(
                              controller: _emergencyPhoneController,
                              keyboardType: TextInputType.phone,
                              decoration: _dec(
                                  hint: 'Emergency contact phone',
                                  icon: Icons.phone_callback_outlined)),
                        ]),
                      ),
                      Step(
                        title: const Text('Booking Details'),
                        isActive: _currentStep >= 1,
                        state: _currentStep > 1
                            ? StepState.complete
                            : StepState.indexed,
                        content: Column(children: [
                          _FieldLabel(label: 'Preferred Move In Date'),
                          const SizedBox(height: 6),
                          GestureDetector(
                            onTap: _pickMoveInDate,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 14),
                              decoration: BoxDecoration(
                                  color: Colors.grey.shade100,
                                  borderRadius: BorderRadius.circular(10)),
                              child: Row(children: [
                                const Icon(Icons.calendar_today_outlined,
                                    color: Colors.deepPurple, size: 20),
                                const SizedBox(width: 12),
                                Text(
                                    _selectedMoveInDate != null
                                        ? _moveInController.text
                                        : 'Select move in date',
                                    style: TextStyle(
                                        color: _selectedMoveInDate != null
                                            ? Colors.black87
                                            : Colors.grey,
                                        fontSize: 14)),
                                const Spacer(),
                                const Icon(Icons.arrow_drop_down,
                                    color: Colors.grey),
                              ]),
                            ),
                          ),
                          const SizedBox(height: 14),
                          _FieldLabel(label: 'Expected Stay Duration'),
                          const SizedBox(height: 6),
                          DropdownButtonFormField<String>(
                              value: _selectedStayDuration,
                              decoration: _dec(
                                  hint: 'Select duration',
                                  icon: Icons.timelapse_outlined),
                              items: [
                                '1 Month',
                                '3 Months',
                                '6 Months',
                                '1 Year',
                                'More than 1 Year'
                              ]
                                  .map((d) => DropdownMenuItem(
                                      value: d, child: Text(d)))
                                  .toList(),
                              onChanged: (v) =>
                                  setState(() => _selectedStayDuration = v!)),
                          const SizedBox(height: 14),
                          _FieldLabel(label: 'Payment Method'),
                          const SizedBox(height: 6),
                          DropdownButtonFormField<String>(
                              value: _selectedPaymentMethod,
                              decoration: _dec(
                                  hint: 'Select payment method',
                                  icon: Icons.payment_outlined),
                              items: ['JazzCash', 'EasyPaisa', 'Bank Transfer']
                                  .map((p) => DropdownMenuItem(
                                      value: p, child: Text(p)))
                                  .toList(),
                              onChanged: (v) =>
                                  setState(() => _selectedPaymentMethod = v!)),
                          const SizedBox(height: 14),
                          _FieldLabel(label: 'Your Lifestyle'),
                          const SizedBox(height: 8),
                          Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: _lifestyle.keys.map((key) {
                                final sel = _lifestyle[key]!;
                                return GestureDetector(
                                  onTap: () =>
                                      setState(() => _lifestyle[key] = !sel),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 8),
                                    decoration: BoxDecoration(
                                        color: sel
                                            ? Colors.deepPurple
                                            : Colors.grey.shade100,
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                            color: sel
                                                ? Colors.deepPurple
                                                : Colors.grey.shade300)),
                                    child: Text(key,
                                        style: TextStyle(
                                            fontSize: 13,
                                            color: sel
                                                ? Colors.white
                                                : Colors.grey.shade700,
                                            fontWeight: FontWeight.w500)),
                                  ),
                                );
                              }).toList()),
                          const SizedBox(height: 14),
                          _FieldLabel(label: 'Message to Landlord'),
                          const SizedBox(height: 6),
                          TextFormField(
                              controller: _messageController,
                              maxLines: 4,
                              decoration: _dec(
                                  hint: 'Introduce yourself...',
                                  icon: Icons.message_outlined)),
                        ]),
                      ),
                      Step(
                        title: const Text('Review'),
                        isActive: _currentStep >= 2,
                        state: StepState.indexed,
                        content: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _ReviewSection(title: 'Personal Information'),
                              _ReviewRow(
                                  label: 'Name', value: _nameController.text),
                              _ReviewRow(
                                  label: 'Email', value: _emailController.text),
                              _ReviewRow(
                                  label: 'Phone', value: _phoneController.text),
                              _ReviewRow(
                                  label: 'Gender', value: _selectedGender),
                              _ReviewRow(
                                  label: 'Occupation',
                                  value: _selectedOccupation),
                              _ReviewRow(
                                  label: 'CNIC', value: _cnicController.text),
                              const SizedBox(height: 14),
                              _ReviewSection(title: 'Booking Details'),
                              _ReviewRow(
                                  label: 'Move In',
                                  value: _moveInController.text),
                              _ReviewRow(
                                  label: 'Stay Duration',
                                  value: _selectedStayDuration),
                              _ReviewRow(
                                  label: 'Payment',
                                  value: _selectedPaymentMethod),
                              _ReviewRow(
                                  label: 'Lifestyle',
                                  value: _lifestyle.entries
                                      .where((e) => e.value)
                                      .map((e) => e.key)
                                      .join(', ')),
                              const SizedBox(height: 14),
                              _ReviewSection(title: 'Property Details'),
                              _ReviewRow(
                                  label: 'Property',
                                  value: data['title'] ?? ''),
                              _ReviewRow(
                                  label: 'Location',
                                  value: data['location'] ?? ''),
                              _ReviewRow(
                                  label: 'Monthly Rent',
                                  value: 'Rs. ${data['price'] ?? '0'}'),
                              const SizedBox(height: 16),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                    color: Colors.grey.shade50,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                        color: Colors.grey.shade200)),
                                child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Checkbox(
                                          value: _agreedToTerms,
                                          activeColor: Colors.deepPurple,
                                          onChanged: (v) => setState(
                                              () => _agreedToTerms = v!)),
                                      Expanded(
                                          child: Padding(
                                        padding: const EdgeInsets.only(top: 12),
                                        child: Text(
                                          'I agree to the Square Space terms and conditions and confirm that all information provided is accurate.',
                                          style: TextStyle(
                                              fontSize: 13,
                                              color: Colors.grey.shade700,
                                              height: 1.4),
                                        ),
                                      )),
                                    ]),
                              ),
                            ]),
                      ),
                    ],
                  ),
                ),
              ]),
            ),
    );
  }
}

// ╔══════════════════════════════════════════════════════════╗
// ║              BOOKING CONFIRMATION SCREEN                 ║
// ╚══════════════════════════════════════════════════════════╝

class BookingConfirmationScreen extends StatelessWidget {
  final String propertyId;
  final Map<String, dynamic> propertyData;
  const BookingConfirmationScreen(
      {Key? key, required this.propertyId, required this.propertyData})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    final data = propertyData;
    final title = data['title'] ?? 'No Title';
    final location = data['location'] ?? '';
    final price = data['price'] ?? '0';
    final type = data['type'] ?? 'Room';
    final images = List<String>.from(data['images'] ?? []);
    final totalDue = (int.tryParse(price) ?? 0) * 2 + 500;

    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: const Text('Booking Summary',
            style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // ─── Payment Required Banner ─────────────────────
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
                color: Colors.deepPurple.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.deepPurple.shade200)),
            child: Row(children: [
              Icon(Icons.info_outline, color: Colors.deepPurple.shade700),
              const SizedBox(width: 10),
              Expanded(
                  child: Text(
                'Payment required to submit your booking. Funds will be held in escrow until the landlord approves.',
                style: TextStyle(
                    fontSize: 12,
                    color: Colors.deepPurple.shade700,
                    height: 1.4),
              )),
            ]),
          ),

          const SizedBox(height: 16),

          // ─── Property Card ────────────────────────────────
          Container(
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                      color: Colors.grey.shade200,
                      blurRadius: 8,
                      offset: const Offset(0, 4))
                ]),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ClipRRect(
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(16)),
                child: images.isNotEmpty
                    ? Image.network(images[0],
                        height: 180, width: double.infinity, fit: BoxFit.cover)
                    : Container(
                        height: 180,
                        width: double.infinity,
                        color: Colors.deepPurple.shade50,
                        child: const Icon(Icons.home,
                            size: 60, color: Colors.deepPurple)),
              ),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                                child: Text(title,
                                    style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold))),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                  color: Colors.deepPurple.shade50,
                                  borderRadius: BorderRadius.circular(20)),
                              child: Text(type,
                                  style: const TextStyle(
                                      fontSize: 12,
                                      color: Colors.deepPurple,
                                      fontWeight: FontWeight.w600)),
                            ),
                          ]),
                      const SizedBox(height: 6),
                      Row(children: [
                        const Icon(Icons.location_on_outlined,
                            size: 14, color: Colors.grey),
                        const SizedBox(width: 4),
                        Expanded(
                            child: Text(location,
                                style: const TextStyle(
                                    fontSize: 13, color: Colors.grey))),
                      ]),
                      const SizedBox(height: 10),
                      Row(children: [
                        const Text('Monthly Rent: ',
                            style: TextStyle(fontSize: 14, color: Colors.grey)),
                        Text('Rs. $price',
                            style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Colors.deepPurple)),
                      ]),
                    ]),
              ),
            ]),
          ),

          const SizedBox(height: 20),

          // ─── Booking Summary ──────────────────────────────
          const Text('Booking Summary',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          _InfoCard(
              child: Column(children: [
            _ReviewRow(label: 'Move In', value: data['moveInDate'] ?? ''),
            const Divider(height: 16),
            _ReviewRow(label: 'Stay', value: data['stayDuration'] ?? '1 Month'),
            const Divider(height: 16),
            _ReviewRow(
                label: 'Payment', value: data['paymentMethod'] ?? 'JazzCash'),
            const Divider(height: 16),
            _ReviewRow(label: 'Tenant', value: data['tenantName'] ?? ''),
          ])),

          const SizedBox(height: 20),

          // ─── Price Breakdown ──────────────────────────────
          const Text('Price Breakdown',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                      color: Colors.grey.shade200,
                      blurRadius: 8,
                      offset: const Offset(0, 4))
                ]),
            child: Column(children: [
              _PriceRow(
                  label: 'Monthly Rent', value: 'Rs. $price', isBold: false),
              const Divider(height: 20),
              _PriceRow(
                  label: 'Security Deposit', value: 'Rs. 10000', isBold: false),
              const Divider(height: 20),
              _PriceRow(label: 'Platform Fee', value: 'Rs. 100', isBold: false),
              const Divider(height: 20),
              _PriceRow(
                  label: 'Total Due Now', value: 'Rs. $totalDue', isBold: true),
            ]),
          ),

          const SizedBox(height: 16),

          // ─── Escrow Info ──────────────────────────────────
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.blue.shade200)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.security_outlined,
                  color: Colors.blue.shade700, size: 20),
              const SizedBox(width: 10),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text('How Escrow Works',
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: Colors.blue.shade700)),
                    const SizedBox(height: 6),
                    _EscrowStep(
                        number: '1',
                        text: 'You pay now → funds locked in escrow'),
                    _EscrowStep(
                        number: '2',
                        text: 'Landlord reviews your booking request'),
                    _EscrowStep(
                        number: '3',
                        text: 'Landlord approves → funds released to landlord'),
                    _EscrowStep(
                        number: '✕',
                        text: 'Landlord rejects → full refund to you'),
                  ])),
            ]),
          ),

          const SizedBox(height: 24),

          // ─── Proceed to Payment Button ────────────────────
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => PaymentScreen(
                          bookingId: '',
                          bookingData: data,
                          totalAmount: totalDue,
                          propertyId: propertyId,
                          isNewBooking: true,
                        )),
              ),
              icon: const Icon(Icons.lock_outline),
              label: Text('Pay Rs. $totalDue & Confirm Booking',
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.deepPurple,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12))),
            ),
          ),
          const SizedBox(height: 30),
        ]),
      ),
    );
  }
}

/// Small numbered step widget for escrow explanation
class _EscrowStep extends StatelessWidget {
  final String number;
  final String text;
  const _EscrowStep({required this.number, required this.text});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 18,
            height: 18,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: Colors.blue.shade700, shape: BoxShape.circle),
            child: Text(number,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.bold)),
          ),
          const SizedBox(width: 8),
          Expanded(
              child: Text(text,
                  style: TextStyle(
                      fontSize: 12, color: Colors.blue.shade700, height: 1.3))),
        ]),
      );
}

// ╔══════════════════════════════════════════════════════════╗
// ║                BOOKING DETAIL SCREEN                     ║
// ╚══════════════════════════════════════════════════════════╝

class BookingDetailScreen extends StatefulWidget {
  final String bookingId;
  const BookingDetailScreen({Key? key, required this.bookingId})
      : super(key: key);
  @override
  State<BookingDetailScreen> createState() => _BookingDetailScreenState();
}

class _BookingDetailScreenState extends State<BookingDetailScreen> {
  final String currentUserId = FirebaseAuth.instance.currentUser!.uid;

  void _cancelBooking(String status, String escrowStatus) async {
    if (status.toLowerCase() == 'accepted') {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Accepted bookings cannot be cancelled. Please contact admin.'),
          backgroundColor: Colors.red));
      return;
    }
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Cancel Booking'),
        content: Text(escrowStatus == 'held_in_escrow'
            ? 'Cancelling will refund your payment back to you. Are you sure?'
            : 'Are you sure you want to cancel this booking request?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context), child: const Text('No')),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              await FirebaseFirestore.instance
                  .collection('bookings')
                  .doc(widget.bookingId)
                  .update({
                'status': 'Cancelled',
                'updatedAt': FieldValue.serverTimestamp(),
              });
              if (escrowStatus == 'held_in_escrow') {
                final txSnap = await FirebaseFirestore.instance
                    .collection('transactions')
                    .where('bookingId', isEqualTo: widget.bookingId)
                    .get();
                for (final doc in txSnap.docs) {
                  await doc.reference.update({
                    'status': 'refunded',
                    'updatedAt': FieldValue.serverTimestamp()
                  });
                }
                await FirebaseFirestore.instance
                    .collection('bookings')
                    .doc(widget.bookingId)
                    .update({'escrowStatus': 'refunded'});
              }
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(escrowStatus == 'held_in_escrow'
                        ? 'Booking cancelled. Refund will be processed.'
                        : 'Booking cancelled successfully'),
                    backgroundColor: Colors.orange));
                Navigator.pop(context);
              }
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8))),
            child: const Text('Yes, Cancel'),
          ),
        ],
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return Colors.orange;
      case 'accepted':
        return Colors.green;
      case 'rejected':
        return Colors.red;
      case 'cancelled':
        return Colors.grey;
      default:
        return Colors.grey;
    }
  }

  IconData _getStatusIcon(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return Icons.pending_outlined;
      case 'accepted':
        return Icons.check_circle_outline;
      case 'rejected':
        return Icons.cancel_outlined;
      case 'cancelled':
        return Icons.do_not_disturb_outlined;
      default:
        return Icons.help_outline;
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.grey.shade100,
        appBar: AppBar(
          title: const Text('Booking Details',
              style: TextStyle(fontWeight: FontWeight.bold)),
          backgroundColor: Colors.deepPurple,
          foregroundColor: Colors.white,
          elevation: 0,
        ),
        body: StreamBuilder<DocumentSnapshot>(
          stream: FirebaseFirestore.instance
              .collection('bookings')
              .doc(widget.bookingId)
              .snapshots(),
          builder: (_, snap) {
            if (snap.connectionState == ConnectionState.waiting) {
              return const Center(
                  child: CircularProgressIndicator(color: Colors.deepPurple));
            }
            if (snap.hasError || !snap.hasData || !snap.data!.exists) {
              return const Center(child: Text('Booking not found'));
            }

            final data = snap.data!.data() as Map<String, dynamic>;
            final status = data['status'] ?? 'Pending';
            final escrowStatus = data['escrowStatus'] ?? 'held_in_escrow';
            final tenantName = data['tenantName'] ?? 'Unknown';
            final tenantEmail = data['tenantEmail'] ?? '';
            final tenantPhone = data['tenantPhone'] ?? '';
            final tenantImage = data['tenantImage'] ?? '';
            final tenantOcc = data['tenantOccupation'] ?? '';
            final tenantLife = data['tenantLifestyle'] ?? '';
            final propertyTitle = data['propertyTitle'] ?? '';
            final propertyLoc = data['propertyLocation'] ?? '';
            final amount = data['amount'] ?? '0';
            final moveInDate = data['moveInDate'] ?? 'Not set';
            final message = data['message'] ?? '';
            final paymentMethod = data['paymentMethod'] ?? '';
            final landlordId = data['landlordId'] ?? '';
            final createdAt = data['createdAt'] != null
                ? (data['createdAt'] as Timestamp).toDate()
                : DateTime.now();
            final updatedAt = data['updatedAt'] != null
                ? (data['updatedAt'] as Timestamp).toDate()
                : DateTime.now();
            final totalAmount = (int.tryParse(amount) ?? 0) * 2 + 500;
            final statusColor = _getStatusColor(status);
            final isTenant = currentUserId != landlordId;

            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ─── Status Banner ─────────────────────
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                          color: statusColor,
                          borderRadius: BorderRadius.circular(16)),
                      child: Row(children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.2),
                              shape: BoxShape.circle),
                          child: Icon(_getStatusIcon(status),
                              color: Colors.white, size: 28),
                        ),
                        const SizedBox(width: 14),
                        Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Booking Status',
                                  style: TextStyle(
                                      color: Colors.white70, fontSize: 12)),
                              Text(status,
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 22,
                                      fontWeight: FontWeight.bold)),
                            ]),
                        const Spacer(),
                        Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              const Text('Last Updated',
                                  style: TextStyle(
                                      color: Colors.white70, fontSize: 10)),
                              Text(
                                  '${updatedAt.day}/${updatedAt.month}/${updatedAt.year}',
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold)),
                            ]),
                      ]),
                    ),

                    const SizedBox(height: 16),

                    // ─── Escrow Status Card ────────────────
                    _EscrowStatusCard(
                        escrowStatus: escrowStatus, totalAmount: totalAmount),

                    const SizedBox(height: 16),

                    // ─── Property Info ─────────────────────
                    _SectionTitle(title: 'Property Information'),
                    const SizedBox(height: 8),
                    _InfoCard(
                        child: Column(children: [
                      _DetailRow(
                          icon: Icons.home_outlined,
                          label: 'Property',
                          value: propertyTitle),
                      const Divider(height: 20),
                      _DetailRow(
                          icon: Icons.location_on_outlined,
                          label: 'Location',
                          value: propertyLoc),
                      const Divider(height: 20),
                      _DetailRow(
                          icon: Icons.account_balance_wallet_outlined,
                          label: 'Monthly Rent',
                          value: 'Rs. $amount'),
                      const Divider(height: 20),
                      _DetailRow(
                          icon: Icons.payment_outlined,
                          label: 'Payment Method',
                          value: paymentMethod),
                    ])),

                    const SizedBox(height: 16),

                    _SectionTitle(title: 'Booking Information'),
                    const SizedBox(height: 8),
                    _InfoCard(
                        child: Column(children: [
                      _DetailRow(
                          icon: Icons.calendar_today_outlined,
                          label: 'Move In Date',
                          value: moveInDate),
                      const Divider(height: 20),
                      _DetailRow(
                          icon: Icons.access_time,
                          label: 'Booked On',
                          value:
                              '${createdAt.day}/${createdAt.month}/${createdAt.year}'),
                      const Divider(height: 20),
                      _DetailRow(
                          icon: Icons.confirmation_num_outlined,
                          label: 'Booking ID',
                          value: widget.bookingId),
                    ])),

                    const SizedBox(height: 16),

                    _SectionTitle(title: 'Tenant Information'),
                    const SizedBox(height: 8),
                    _InfoCard(
                        child: Column(children: [
                      Row(children: [
                        CircleAvatar(
                          radius: 30,
                          backgroundColor: Colors.deepPurple.shade100,
                          backgroundImage: tenantImage.isNotEmpty
                              ? NetworkImage(tenantImage)
                              : null,
                          child: tenantImage.isEmpty
                              ? const Icon(Icons.person,
                                  color: Colors.deepPurple, size: 30)
                              : null,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              Text(tenantName,
                                  style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold)),
                              if (tenantOcc.isNotEmpty)
                                Text(tenantOcc,
                                    style: TextStyle(
                                        fontSize: 13,
                                        color: Colors.grey.shade500)),
                            ])),
                      ]),
                      const SizedBox(height: 14),
                      const Divider(height: 1),
                      const SizedBox(height: 14),
                      _DetailRow(
                          icon: Icons.email_outlined,
                          label: 'Email',
                          value: tenantEmail),
                      const Divider(height: 20),
                      _DetailRow(
                          icon: Icons.phone_outlined,
                          label: 'Phone',
                          value: tenantPhone),
                      if (tenantLife.isNotEmpty) ...[
                        const Divider(height: 20),
                        _DetailRow(
                            icon: Icons.favorite_outline,
                            label: 'Lifestyle',
                            value: tenantLife),
                      ],
                    ])),

                    const SizedBox(height: 16),

                    if (message.isNotEmpty) ...[
                      _SectionTitle(title: 'Message from Tenant'),
                      const SizedBox(height: 8),
                      _InfoCard(
                          child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            const Icon(Icons.format_quote,
                                color: Colors.deepPurple, size: 20),
                            const SizedBox(width: 10),
                            Expanded(
                                child: Text(message,
                                    style: const TextStyle(
                                        fontSize: 14,
                                        color: Colors.black87,
                                        height: 1.5))),
                          ])),
                      const SizedBox(height: 16),
                    ],

                    _SectionTitle(title: 'Price Breakdown'),
                    const SizedBox(height: 8),
                    _InfoCard(
                        child: Column(children: [
                      _PriceRow(
                          label: 'Monthly Rent',
                          value: 'Rs. $amount',
                          isBold: false),
                      const Divider(height: 20),
                      _PriceRow(
                          label: 'Security Deposit',
                          value: 'Rs. $amount',
                          isBold: false),
                      const Divider(height: 20),
                      _PriceRow(
                          label: 'Platform Fee',
                          value: 'Rs. 500',
                          isBold: false),
                      const Divider(height: 20),
                      _PriceRow(
                          label: 'Total Paid',
                          value: 'Rs. $totalAmount',
                          isBold: true),
                    ])),

                    const SizedBox(height: 16),

                    if (status.toLowerCase() == 'pending') ...[
                      _StatusBanner(
                          color: Colors.orange,
                          icon: Icons.hourglass_top_outlined,
                          text:
                              'Your payment is held in escrow. The landlord will review your request and respond soon.'),
                      const SizedBox(height: 16),
                    ],
                    if (status.toLowerCase() == 'accepted') ...[
                      _StatusBanner(
                          color: Colors.green,
                          icon: Icons.check_circle_outline,
                          text:
                              'Booking accepted! Escrow funds have been released to the landlord. Prepare for your move-in.'),
                      const SizedBox(height: 16),
                    ],
                    if (status.toLowerCase() == 'rejected') ...[
                      _StatusBanner(
                          color: Colors.red,
                          icon: Icons.cancel_outlined,
                          text:
                              'Booking rejected. Your payment has been refunded. You can try booking another property.'),
                      const SizedBox(height: 16),
                    ],

                    if (status.toLowerCase() == 'pending' && isTenant) ...[
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: OutlinedButton.icon(
                          onPressed: () => _cancelBooking(status, escrowStatus),
                          icon: const Icon(Icons.cancel_outlined),
                          label: const Text('Cancel & Refund',
                              style: TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.bold)),
                          style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.red,
                              side: const BorderSide(color: Colors.red),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12))),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],

                    if (status.toLowerCase() == 'accepted') ...[
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton.icon(
                          onPressed: () {/* Navigate to messages */},
                          icon: const Icon(Icons.chat_outlined),
                          label: const Text('Contact Landlord',
                              style: TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.bold)),
                          style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.deepPurple,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12))),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],

                    const SizedBox(height: 20),
                  ]),
            );
          },
        ),
      );
}

/// Shows live escrow status
class _EscrowStatusCard extends StatelessWidget {
  final String escrowStatus;
  final int totalAmount;
  const _EscrowStatusCard(
      {required this.escrowStatus, required this.totalAmount});

  @override
  Widget build(BuildContext context) {
    Color color;
    IconData icon;
    String title;
    String subtitle;

    switch (escrowStatus) {
      case 'released':
        color = Colors.green;
        icon = Icons.check_circle_outline;
        title = 'Funds Released to Landlord';
        subtitle = 'Rs. $totalAmount was released after booking approval.';
        break;
      case 'refunded':
        color = Colors.red;
        icon = Icons.replay_outlined;
        title = 'Refund Processed';
        subtitle = 'Rs. $totalAmount was refunded to your account.';
        break;
      default:
        color = Colors.blue;
        icon = Icons.lock_outline;
        title = 'Held in Escrow';
        subtitle =
            'Rs. $totalAmount is securely locked. Released to landlord on approval, or refunded on rejection.';
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withOpacity(0.4))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
              color: color.withOpacity(0.15), shape: BoxShape.circle),
          child: Icon(icon, color: color, size: 24),
        ),
        const SizedBox(width: 12),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Escrow Payment',
              style: TextStyle(fontSize: 11, color: color.withOpacity(0.7))),
          const SizedBox(height: 2),
          Text(title,
              style: TextStyle(
                  fontSize: 14, fontWeight: FontWeight.bold, color: color)),
          const SizedBox(height: 4),
          Text(subtitle,
              style: TextStyle(
                  fontSize: 12, color: color.withOpacity(0.8), height: 1.4)),
        ])),
      ]),
    );
  }
}

class _TxInfoRow extends StatelessWidget {
  final String label;
  final String value;
  const _TxInfoRow({required this.label, required this.value});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child:
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(label,
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
          Text(value,
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87)),
        ]),
      );
}

class _StatusBanner extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String text;
  const _StatusBanner(
      {required this.color, required this.icon, required this.text});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: color.withOpacity(0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withOpacity(0.3))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
              child: Text(text,
                  style: TextStyle(
                      fontSize: 12,
                      color: color.withOpacity(0.85),
                      height: 1.4))),
        ]),
      );
}

// ╔══════════════════════════════════════════════════════════╗
// ║           PAYMENT SCREEN  (ESCROW + BOOKING)             ║
// ╚══════════════════════════════════════════════════════════╝

class PaymentScreen extends StatefulWidget {
  final String bookingId;
  final Map<String, dynamic> bookingData;
  final int totalAmount;
  final bool isNewBooking;
  final String propertyId;

  const PaymentScreen({
    Key? key,
    required this.bookingId,
    required this.bookingData,
    required this.totalAmount,
    this.isNewBooking = false,
    this.propertyId = '',
  }) : super(key: key);

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  final String tenantId = FirebaseAuth.instance.currentUser!.uid;
  final _accountController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  String _selectedMethod = 'JazzCash';
  bool _isProcessing = false;

  final Map<String, Map<String, dynamic>> _methodConfig = {
    'JazzCash': {
      'icon': Icons.phone_android,
      'color': Colors.red,
      'hint': 'Enter 11-digit JazzCash number',
      'label': 'JazzCash Number',
    },
    'EasyPaisa': {
      'icon': Icons.phone_android,
      'color': Color(0xFF00A651),
      'hint': 'Enter 11-digit EasyPaisa number',
      'label': 'EasyPaisa Number',
    },
    'Bank Transfer': {
      'icon': Icons.account_balance,
      'color': Colors.deepPurple,
      'hint': 'Enter bank account number (IBAN)',
      'label': 'Account / IBAN Number',
    },
  };

  @override
  void initState() {
    super.initState();
    _selectedMethod = widget.bookingData['paymentMethod'] ?? 'JazzCash';
  }

  @override
  void dispose() {
    _accountController.dispose();
    super.dispose();
  }

  void _processPayment() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isProcessing = true);

    try {
      await Future.delayed(const Duration(seconds: 2));

      final ref = 'SQ-${DateTime.now().millisecondsSinceEpoch}';
      final data = widget.bookingData;
      String targetBookingId = widget.bookingId;

      if (widget.isNewBooking) {
        final tenantDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(tenantId)
            .get();
        final td = tenantDoc.data() as Map<String, dynamic>;

        final bookingRef =
            await FirebaseFirestore.instance.collection('bookings').add({
          'tenantId': tenantId,
          'tenantName': data['tenantName'] ?? td['name'] ?? '',
          'tenantEmail': data['tenantEmail'] ?? td['email'] ?? '',
          'tenantPhone': data['tenantPhone'] ?? td['phone'] ?? '',
          'tenantImage': td['profileImage'] ?? '',
          'tenantOccupation':
              data['tenantOccupation'] ?? td['occupation'] ?? '',
          'tenantGender': data['tenantGender'] ?? '',
          'tenantCnic': data['tenantCnic'] ?? '',
          'tenantAddress': data['tenantAddress'] ?? '',
          'tenantLifestyle': data['tenantLifestyle'] ?? '',
          'emergencyName': data['emergencyName'] ?? '',
          'emergencyPhone': data['emergencyPhone'] ?? '',
          'landlordId': data['landlordId'],
          'propertyId': widget.propertyId,
          'propertyTitle': data['title'] ?? '',
          'propertyLocation': data['location'] ?? '',
          'amount': data['price'] ?? '0',
          'moveInDate': data['moveInDate'] ?? '',
          'moveInDateTimestamp': data['moveInDateTimestamp'] != null
              ? Timestamp.fromDate(data['moveInDateTimestamp'] as DateTime)
              : FieldValue.serverTimestamp(),
          'stayDuration': data['stayDuration'] ?? '',
          'message': data['message'] ?? '',
          'paymentMethod': _selectedMethod,
          'status': 'Pending',
          'escrowStatus': 'held_in_escrow',
          'paymentStatus': 'paid',
          'transactionRef': ref,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });

        targetBookingId = bookingRef.id;

        await FirebaseFirestore.instance.collection('notifications').add({
          'userId': data['landlordId'],
          'title': 'New Booking Request (Payment Secured)',
          'body':
              '${data['tenantName'] ?? td['name']} has booked ${data['title']}. Payment of Rs. ${widget.totalAmount} is held in escrow.',
          'type': 'booking',
          'isRead': false,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      await FirebaseFirestore.instance.collection('transactions').add({
        'bookingId': targetBookingId,
        'tenantId': tenantId,
        'landlordId': data['landlordId'] ?? '',
        'propertyId': widget.propertyId.isNotEmpty
            ? widget.propertyId
            : data['propertyId'] ?? '',
        'propertyTitle': data['title'] ?? data['propertyTitle'] ?? '',
        'amount': widget.totalAmount.toString(),
        'paymentMethod': _selectedMethod,
        'accountNumber': _accountController.text.trim(),
        'referenceNumber': ref,
        'status': 'held_in_escrow',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      setState(() => _isProcessing = false);
      _showSuccessDialog(ref);
    } catch (e) {
      setState(() => _isProcessing = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Payment failed: $e'), backgroundColor: Colors.red));
    }
  }

  static Future<void> releaseEscrowToLandlord(String bookingId) async {
    final db = FirebaseFirestore.instance;
    await db.collection('bookings').doc(bookingId).update({
      'status': 'Accepted',
      'escrowStatus': 'released',
      'updatedAt': FieldValue.serverTimestamp(),
    });
    final txSnap = await db
        .collection('transactions')
        .where('bookingId', isEqualTo: bookingId)
        .get();
    for (final doc in txSnap.docs) {
      await doc.reference.update({
        'status': 'released',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
  }

  static Future<void> refundEscrowToTenant(String bookingId) async {
    final db = FirebaseFirestore.instance;
    await db.collection('bookings').doc(bookingId).update({
      'status': 'Rejected',
      'escrowStatus': 'refunded',
      'updatedAt': FieldValue.serverTimestamp(),
    });
    final txSnap = await db
        .collection('transactions')
        .where('bookingId', isEqualTo: bookingId)
        .get();
    for (final doc in txSnap.docs) {
      await doc.reference.update({
        'status': 'refunded',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
  }

  void _showSuccessDialog(String ref) => showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                  color: Colors.green, shape: BoxShape.circle),
              child: const Icon(Icons.lock, color: Colors.white, size: 40),
            ),
            const SizedBox(height: 16),
            const Text('Payment Secured in Escrow!',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(
              'Rs. ${widget.totalAmount} is safely held in escrow.\n'
              'Landlord will review your booking.\n'
              '• Approved → funds go to landlord\n'
              '• Rejected → full refund to you',
              style: TextStyle(
                  fontSize: 13, color: Colors.grey.shade600, height: 1.6),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(8)),
              child: Column(children: [
                Text('Reference Number',
                    style:
                        TextStyle(fontSize: 11, color: Colors.grey.shade500)),
                const SizedBox(height: 4),
                Text(ref,
                    style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: Colors.deepPurple)),
              ]),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  int count = 0;
                  Navigator.popUntil(context, (_) => count++ >= 3);
                },
                style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.deepPurple,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                    padding: const EdgeInsets.symmetric(vertical: 14)),
                child: const Text('Done',
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              ),
            ),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final data = widget.bookingData;
    final title = data['title'] ?? data['propertyTitle'] ?? '';
    final location = data['location'] ?? data['propertyLocation'] ?? '';
    final amount = data['price'] ?? data['amount'] ?? '0';
    final moveIn = data['moveInDate'] ?? '';
    final config = _methodConfig[_selectedMethod]!;

    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: const Text('Secure Escrow Payment',
            style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            // ─── What happens banner ──────────────────
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  color: Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.amber.shade300)),
              child: Row(children: [
                Icon(Icons.info_outline,
                    color: Colors.amber.shade800, size: 18),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(
                  'Your payment is locked in escrow and only released when the landlord accepts your booking.',
                  style: TextStyle(
                      fontSize: 12, color: Colors.amber.shade900, height: 1.4),
                )),
              ]),
            ),

            const SizedBox(height: 16),

            // ─── Property Summary ─────────────────────
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.grey.shade200,
                        blurRadius: 8,
                        offset: const Offset(0, 4))
                  ]),
              child: Row(children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                      color: Colors.deepPurple.shade50,
                      borderRadius: BorderRadius.circular(12)),
                  child: const Icon(Icons.home_outlined,
                      color: Colors.deepPurple, size: 28),
                ),
                const SizedBox(width: 12),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(title,
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.bold),
                          overflow: TextOverflow.ellipsis),
                      Text(location,
                          style: TextStyle(
                              fontSize: 12, color: Colors.grey.shade500),
                          overflow: TextOverflow.ellipsis),
                      if (moveIn.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text('Move-in: $moveIn',
                            style: TextStyle(
                                fontSize: 12, color: Colors.teal.shade700)),
                      ],
                    ])),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text('Rs. $amount',
                      style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Colors.deepPurple)),
                  Text('/month',
                      style:
                          TextStyle(fontSize: 11, color: Colors.grey.shade400)),
                ]),
              ]),
            ),

            const SizedBox(height: 20),

            // ─── Amount Breakdown ─────────────────────
            const Text('Amount Due',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            _InfoCard(
                child: Column(children: [
              _PriceRow(
                  label: 'Monthly Rent', value: 'Rs. $amount', isBold: false),
              const Divider(height: 20),
              _PriceRow(
                  label: 'Security Deposit',
                  value: 'Rs. $amount',
                  isBold: false),
              const Divider(height: 20),
              _PriceRow(label: 'Platform Fee', value: 'Rs. 500', isBold: false),
              const Divider(height: 20),
              _PriceRow(
                  label: 'Total Payable',
                  value: 'Rs. ${widget.totalAmount}',
                  isBold: true),
            ])),

            const SizedBox(height: 20),

            // ─── Payment Method Selector ──────────────
            const Text('Payment Method',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),

            Row(
                children: _methodConfig.keys.map((method) {
              final cfg = _methodConfig[method]!;
              final isSelected = method == _selectedMethod;
              return Expanded(
                child: GestureDetector(
                  onTap: () => setState(() {
                    _selectedMethod = method;
                    _accountController.clear();
                  }),
                  child: Container(
                    margin: EdgeInsets.only(
                        right: method != 'Bank Transfer' ? 8 : 0),
                    padding:
                        const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? (cfg['color'] as Color).withOpacity(0.08)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: isSelected
                              ? cfg['color'] as Color
                              : Colors.grey.shade200,
                          width: isSelected ? 2 : 1),
                      boxShadow: [
                        BoxShadow(color: Colors.grey.shade200, blurRadius: 4)
                      ],
                    ),
                    child: Column(children: [
                      Icon(cfg['icon'] as IconData,
                          color:
                              isSelected ? cfg['color'] as Color : Colors.grey,
                          size: 24),
                      const SizedBox(height: 6),
                      Text(method,
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              color: isSelected
                                  ? cfg['color'] as Color
                                  : Colors.grey.shade600),
                          textAlign: TextAlign.center),
                    ]),
                  ),
                ),
              );
            }).toList()),

            const SizedBox(height: 20),

            // ─── Account Number Input ─────────────────
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.grey.shade200,
                        blurRadius: 8,
                        offset: const Offset(0, 4))
                  ]),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Icon(config['icon'] as IconData,
                          color: config['color'] as Color, size: 20),
                      const SizedBox(width: 8),
                      Text(config['label'] as String,
                          style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87)),
                    ]),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _accountController,
                      // ── Only allow digits; cap at 11 for mobile wallets ──
                      keyboardType: TextInputType.number,
                      maxLength: _selectedMethod != 'Bank Transfer' ? 11 : null,
                      decoration: InputDecoration(
                        hintText: config['hint'] as String,
                        // Hide the built-in counter; we show our own helper text
                        counterText: '',
                        filled: true,
                        fillColor: Colors.grey.shade100,
                        prefixIcon: Icon(config['icon'] as IconData,
                            color: config['color'] as Color),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 14),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide.none),
                        focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(
                                color: config['color'] as Color, width: 2)),
                        errorBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: Colors.red)),
                      ),
                      // ── UPDATED VALIDATOR ─────────────────────────────────
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return '${config['label']} is required';
                        }
                        // JazzCash & EasyPaisa: exactly 11 digits
                        if (_selectedMethod == 'JazzCash' ||
                            _selectedMethod == 'EasyPaisa') {
                          if (v.trim().length != 11) {
                            return '${config['label']} must be exactly 11 digits';
                          }
                          // Ensure all characters are digits
                          if (!RegExp(r'^\d{11}$').hasMatch(v.trim())) {
                            return '${config['label']} must contain digits only';
                          }
                        }
                        // Bank Transfer: just require non-empty (already checked above)
                        return null;
                      },
                      // ─────────────────────────────────────────────────────
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _selectedMethod == 'Bank Transfer'
                          ? 'Transfer Rs. ${widget.totalAmount} to Square Space escrow account.'
                          : 'Enter your 11-digit mobile wallet number. You will receive a confirmation on this number.',
                      style: TextStyle(
                          fontSize: 11,
                          color: Colors.grey.shade500,
                          height: 1.4),
                    ),
                  ]),
            ),

            const SizedBox(height: 16),

            // ─── Escrow Protection Box ────────────────
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.blue.shade100)),
              child:
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.lock_outline, color: Colors.blue.shade700, size: 20),
                const SizedBox(width: 10),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text('Escrow Protection',
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: Colors.blue.shade700)),
                      const SizedBox(height: 4),
                      Text(
                        '✅ Landlord ACCEPTS → Rs. ${widget.totalAmount} released to landlord\n'
                        '❌ Landlord REJECTS → Full refund to you',
                        style: TextStyle(
                            fontSize: 12,
                            color: Colors.blue.shade700,
                            height: 1.6),
                      ),
                    ])),
              ]),
            ),

            const SizedBox(height: 24),

            // ─── Pay & Book Button ────────────────────
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: _isProcessing ? null : _processPayment,
                style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.deepPurple,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: Colors.deepPurple.shade200,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                    elevation: 2),
                child: _isProcessing
                    ? const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                            SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                    color: Colors.white, strokeWidth: 2)),
                            SizedBox(width: 12),
                            Text('Securing Payment...',
                                style: TextStyle(
                                    fontSize: 16, fontWeight: FontWeight.bold)),
                          ])
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                            const Icon(Icons.lock_outline, size: 20),
                            const SizedBox(width: 10),
                            Text(
                                'Pay Rs. ${widget.totalAmount} & Submit Booking',
                                style: const TextStyle(
                                    fontSize: 15, fontWeight: FontWeight.bold)),
                          ]),
              ),
            ),

            const SizedBox(height: 30),
          ]),
        ),
      ),
    );
  }
}
