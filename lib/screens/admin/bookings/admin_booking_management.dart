import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AdminBookingManagementScreen extends StatefulWidget {
  const AdminBookingManagementScreen({Key? key}) : super(key: key);

  @override
  State<AdminBookingManagementScreen> createState() =>
      _AdminBookingManagementScreenState();
}

class _AdminBookingManagementScreenState
    extends State<AdminBookingManagementScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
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

  Stream<QuerySnapshot> _getStream(String status) {
    if (status == 'All') {
      return FirebaseFirestore.instance
          .collection('bookings')
          .orderBy('createdAt', descending: true)
          .snapshots();
    }
    return FirebaseFirestore.instance
        .collection('bookings')
        .where('status', isEqualTo: status)
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: const Text(
          'Booking Management',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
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
              stream: FirebaseFirestore.instance
                  .collection('bookings')
                  .snapshots(),
              badgeColor: Colors.white,
            ),
            _TabWithBadge(
              label: 'Pending',
              stream: FirebaseFirestore.instance
                  .collection('bookings')
                  .where('status', isEqualTo: 'Pending')
                  .snapshots(),
              badgeColor: Colors.orange,
            ),
            _TabWithBadge(
              label: 'Accepted',
              stream: FirebaseFirestore.instance
                  .collection('bookings')
                  .where('status', isEqualTo: 'Accepted')
                  .snapshots(),
              badgeColor: Colors.green,
            ),
            _TabWithBadge(
              label: 'Rejected',
              stream: FirebaseFirestore.instance
                  .collection('bookings')
                  .where('status', isEqualTo: 'Rejected')
                  .snapshots(),
              badgeColor: Colors.red,
            ),
            _TabWithBadge(
              label: 'Cancelled',
              stream: FirebaseFirestore.instance
                  .collection('bookings')
                  .where('status', isEqualTo: 'Cancelled')
                  .snapshots(),
              badgeColor: Colors.grey,
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          // ---- Summary Bar ----
          Container(
            color: Colors.deepPurple,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Row(
              children: [
                _SummaryTile(
                  label: 'Total',
                  color: Colors.white,
                  stream: FirebaseFirestore.instance
                      .collection('bookings')
                      .snapshots(),
                ),
                const SizedBox(width: 8),
                _SummaryTile(
                  label: 'Pending',
                  color: Colors.orange,
                  stream: FirebaseFirestore.instance
                      .collection('bookings')
                      .where('status', isEqualTo: 'Pending')
                      .snapshots(),
                ),
                const SizedBox(width: 8),
                _SummaryTile(
                  label: 'Accepted',
                  color: Colors.greenAccent,
                  stream: FirebaseFirestore.instance
                      .collection('bookings')
                      .where('status', isEqualTo: 'Accepted')
                      .snapshots(),
                ),
                const SizedBox(width: 8),
                _SummaryTile(
                  label: 'Rejected',
                  color: Colors.redAccent,
                  stream: FirebaseFirestore.instance
                      .collection('bookings')
                      .where('status', isEqualTo: 'Rejected')
                      .snapshots(),
                ),
              ],
            ),
          ),

          // ---- Search Bar ----
          Container(
            color: Colors.white,
            padding: const EdgeInsets.all(12),
            child: TextField(
              onChanged: (value) =>
                  setState(() => _searchQuery = value.toLowerCase()),
              decoration: InputDecoration(
                hintText: 'Search by tenant, property...',
                prefixIcon: const Icon(Icons.search, color: Colors.deepPurple),
                filled: true,
                fillColor: Colors.grey.shade100,
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),

          // ---- Tab Views ----
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _BookingsList(
                  stream: _getStream('All'),
                  searchQuery: _searchQuery,
                  getStatusColor: _getStatusColor,
                  getStatusIcon: _getStatusIcon,
                  emptyMessage: 'No bookings found',
                ),
                _BookingsList(
                  stream: _getStream('Pending'),
                  searchQuery: _searchQuery,
                  getStatusColor: _getStatusColor,
                  getStatusIcon: _getStatusIcon,
                  emptyMessage: 'No pending bookings',
                ),
                _BookingsList(
                  stream: _getStream('Accepted'),
                  searchQuery: _searchQuery,
                  getStatusColor: _getStatusColor,
                  getStatusIcon: _getStatusIcon,
                  emptyMessage: 'No accepted bookings',
                ),
                _BookingsList(
                  stream: _getStream('Rejected'),
                  searchQuery: _searchQuery,
                  getStatusColor: _getStatusColor,
                  getStatusIcon: _getStatusIcon,
                  emptyMessage: 'No rejected bookings',
                ),
                _BookingsList(
                  stream: _getStream('Cancelled'),
                  searchQuery: _searchQuery,
                  getStatusColor: _getStatusColor,
                  getStatusIcon: _getStatusIcon,
                  emptyMessage: 'No cancelled bookings',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// =====================
// Summary Tile
// =====================
class _SummaryTile extends StatelessWidget {
  final String label;
  final Color color;
  final Stream<QuerySnapshot> stream;

  const _SummaryTile({
    required this.label,
    required this.color,
    required this.stream,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: StreamBuilder<QuerySnapshot>(
        stream: stream,
        builder: (context, snapshot) {
          final count = snapshot.hasData ? snapshot.data!.docs.length : 0;
          return Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
                Text(
                  label,
                  style: const TextStyle(fontSize: 10, color: Colors.white70),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// =====================
// Tab With Badge
// =====================
class _TabWithBadge extends StatelessWidget {
  final String label;
  final Stream<QuerySnapshot> stream;
  final Color badgeColor;

  const _TabWithBadge({
    required this.label,
    required this.stream,
    required this.badgeColor,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: stream,
      builder: (context, snapshot) {
        final count = snapshot.hasData ? snapshot.data!.docs.length : 0;
        return Tab(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label),
              if (count > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: badgeColor,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(
                      fontSize: 10,
                      color: badgeColor == Colors.white
                          ? Colors.deepPurple
                          : Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

// =====================
// Bookings List
// =====================
class _BookingsList extends StatelessWidget {
  final Stream<QuerySnapshot> stream;
  final String searchQuery;
  final Color Function(String) getStatusColor;
  final IconData Function(String) getStatusIcon;
  final String emptyMessage;

  const _BookingsList({
    required this.stream,
    required this.searchQuery,
    required this.getStatusColor,
    required this.getStatusIcon,
    required this.emptyMessage,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: stream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: Colors.deepPurple),
          );
        }
        if (snapshot.hasError) {
          return const Center(child: Text('Something went wrong.'));
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.bookmark_outline, size: 80, color: Colors.grey.shade300),
                const SizedBox(height: 16),
                Text(
                  emptyMessage,
                  style: TextStyle(
                    fontSize: 18,
                    color: Colors.grey.shade500,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          );
        }

        final docs = snapshot.data!.docs.where((doc) {
          final data = doc.data() as Map<String, dynamic>;
          final tenant = (data['tenantName'] ?? '').toString().toLowerCase();
          final property = (data['propertyTitle'] ?? '').toString().toLowerCase();
          final location = (data['propertyLocation'] ?? '').toString().toLowerCase();
          final status = (data['status'] ?? '').toString().toLowerCase();
          return tenant.contains(searchQuery) ||
              property.contains(searchQuery) ||
              location.contains(searchQuery) ||
              status.contains(searchQuery);
        }).toList();

        if (docs.isEmpty) {
          return Center(
            child: Text(
              'No results for "$searchQuery"',
              style: TextStyle(fontSize: 16, color: Colors.grey.shade500),
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final doc = docs[index];
            final data = doc.data() as Map<String, dynamic>;
            return _BookingCard(
              bookingId: doc.id,
              data: data,
              getStatusColor: getStatusColor,
              getStatusIcon: getStatusIcon,
            );
          },
        );
      },
    );
  }
}

// =====================
// Booking Card
// =====================
class _BookingCard extends StatelessWidget {
  final String bookingId;
  final Map<String, dynamic> data;
  final Color Function(String) getStatusColor;
  final IconData Function(String) getStatusIcon;

  const _BookingCard({
    required this.bookingId,
    required this.data,
    required this.getStatusColor,
    required this.getStatusIcon,
  });

  @override
  Widget build(BuildContext context) {
    final propertyTitle = data['propertyTitle'] ?? 'Unknown Property';
    final propertyLocation = data['propertyLocation'] ?? '';
    final tenantName = data['tenantName'] ?? 'Unknown Tenant';
    final tenantEmail = data['tenantEmail'] ?? '';
    final tenantImage = data['tenantImage'] ?? '';
    final amount = data['amount'] ?? '0';
    final status = data['status'] ?? 'Pending';
    final moveInDate = data['moveInDate'] ?? 'N/A';
    final paymentMethod = data['paymentMethod'] ?? 'N/A';
    final stayDuration = data['stayDuration'] ?? '';
    final createdAt = data['createdAt'] != null
        ? (data['createdAt'] as Timestamp).toDate()
        : DateTime.now();

    final statusColor = getStatusColor(status);

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) =>
                AdminBookingDetailScreen(bookingId: bookingId),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.shade200,
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          children: [
            Container(
              height: 4,
              decoration: BoxDecoration(
                color: statusColor,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        radius: 24,
                        backgroundColor: Colors.deepPurple.shade100,
                        backgroundImage: tenantImage.isNotEmpty
                            ? NetworkImage(tenantImage)
                            : null,
                        child: tenantImage.isEmpty
                            ? const Icon(Icons.person, color: Colors.deepPurple, size: 24)
                            : null,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tenantName,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              tenantEmail,
                              style: const TextStyle(fontSize: 12, color: Colors.grey),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: statusColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: statusColor),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(getStatusIcon(status), size: 12, color: statusColor),
                            const SizedBox(width: 4),
                            Text(
                              status,
                              style: TextStyle(
                                fontSize: 11,
                                color: statusColor,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Divider(height: 1),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Icon(Icons.home_outlined, size: 14, color: Colors.deepPurple),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          propertyTitle,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.location_on_outlined, size: 14, color: Colors.grey),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          propertyLocation,
                          style: const TextStyle(fontSize: 12, color: Colors.grey),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _DetailChip(
                          icon: Icons.account_balance_wallet_outlined,
                          label: 'Rs. $amount/mo',
                          color: Colors.deepPurple,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _DetailChip(
                          icon: Icons.calendar_today_outlined,
                          label: moveInDate,
                          color: Colors.teal,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _DetailChip(
                          icon: Icons.payment_outlined,
                          label: paymentMethod,
                          color: Colors.orange,
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (stayDuration.isNotEmpty)
                        Expanded(
                          child: _DetailChip(
                            icon: Icons.timelapse_outlined,
                            label: stayDuration,
                            color: Colors.blue,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Booked: ${createdAt.day}/${createdAt.month}/${createdAt.year}',
                        style: TextStyle(fontSize: 11, color: Colors.grey.shade400),
                      ),
                      Row(
                        children: [
                          Text(
                            'View Details',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.deepPurple,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const Icon(Icons.arrow_forward_ios,
                              size: 12, color: Colors.deepPurple),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =====================
// Detail Chip
// =====================
class _DetailChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _DetailChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: color,
                fontWeight: FontWeight.w600,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

// =====================
// Admin Booking Detail Screen  ← THIS WAS MISSING
// =====================
class AdminBookingDetailScreen extends StatefulWidget {
  final String bookingId;

  const AdminBookingDetailScreen({Key? key, required this.bookingId})
      : super(key: key);

  @override
  State<AdminBookingDetailScreen> createState() =>
      _AdminBookingDetailScreenState();
}

class _AdminBookingDetailScreenState extends State<AdminBookingDetailScreen> {
  bool _isUpdating = false;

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

  Future<void> _updateStatus(String newStatus) async {
    setState(() => _isUpdating = true);
    try {
      await FirebaseFirestore.instance
          .collection('bookings')
          .doc(widget.bookingId)
          .update({'status': newStatus});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Booking $newStatus successfully'),
            backgroundColor: _getStatusColor(newStatus),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isUpdating = false);
    }
  }

  void _showConfirmDialog(String action, String newStatus) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('$action Booking?'),
        content: Text('Are you sure you want to $action this booking?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _getStatusColor(newStatus),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              _updateStatus(newStatus);
            },
            child: Text(action, style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: const Text(
          'Booking Details',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('bookings')
            .doc(widget.bookingId)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: Colors.deepPurple),
            );
          }
          if (snapshot.hasError || !snapshot.hasData || !snapshot.data!.exists) {
            return const Center(child: Text('Booking not found.'));
          }

          final data = snapshot.data!.data() as Map<String, dynamic>;
          final status = data['status'] ?? 'Pending';
          final statusColor = _getStatusColor(status);
          final propertyTitle = data['propertyTitle'] ?? 'Unknown Property';
          final propertyLocation = data['propertyLocation'] ?? '';
          final tenantName = data['tenantName'] ?? 'Unknown Tenant';
          final tenantEmail = data['tenantEmail'] ?? '';
          final tenantPhone = data['tenantPhone'] ?? '';
          final tenantImage = data['tenantImage'] ?? '';
          final amount = data['amount'] ?? '0';
          final moveInDate = data['moveInDate'] ?? 'N/A';
          final paymentMethod = data['paymentMethod'] ?? 'N/A';
          final stayDuration = data['stayDuration'] ?? 'N/A';
          final notes = data['notes'] ?? '';
          final createdAt = data['createdAt'] != null
              ? (data['createdAt'] as Timestamp).toDate()
              : DateTime.now();

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ---- Status Banner ----
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: statusColor.withOpacity(0.4)),
                  ),
                  child: Row(
                    children: [
                      Icon(_getStatusIcon(status), color: statusColor, size: 32),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Status',
                            style: TextStyle(
                                fontSize: 12, color: Colors.grey.shade600),
                          ),
                          Text(
                            status,
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: statusColor,
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      Text(
                        'ID: ${widget.bookingId.substring(0, 8)}...',
                        style: TextStyle(
                            fontSize: 11, color: Colors.grey.shade500),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // ---- Tenant Info ----
                _SectionCard(
                  title: 'Tenant Information',
                  icon: Icons.person_outline,
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 32,
                        backgroundColor: Colors.deepPurple.shade100,
                        backgroundImage: tenantImage.isNotEmpty
                            ? NetworkImage(tenantImage)
                            : null,
                        child: tenantImage.isEmpty
                            ? const Icon(Icons.person,
                                color: Colors.deepPurple, size: 32)
                            : null,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tenantName,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if (tenantEmail.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  const Icon(Icons.email_outlined,
                                      size: 14, color: Colors.grey),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      tenantEmail,
                                      style: const TextStyle(
                                          fontSize: 13, color: Colors.grey),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            if (tenantPhone.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  const Icon(Icons.phone_outlined,
                                      size: 14, color: Colors.grey),
                                  const SizedBox(width: 4),
                                  Text(
                                    tenantPhone,
                                    style: const TextStyle(
                                        fontSize: 13, color: Colors.grey),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // ---- Property Info ----
                _SectionCard(
                  title: 'Property Information',
                  icon: Icons.home_outlined,
                  child: Column(
                    children: [
                      _InfoRow(
                        icon: Icons.home_outlined,
                        label: 'Property',
                        value: propertyTitle,
                        iconColor: Colors.deepPurple,
                      ),
                      const SizedBox(height: 10),
                      _InfoRow(
                        icon: Icons.location_on_outlined,
                        label: 'Location',
                        value: propertyLocation,
                        iconColor: Colors.red,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // ---- Booking Info ----
                _SectionCard(
                  title: 'Booking Information',
                  icon: Icons.receipt_long_outlined,
                  child: Column(
                    children: [
                      _InfoRow(
                        icon: Icons.account_balance_wallet_outlined,
                        label: 'Amount',
                        value: 'Rs. $amount / month',
                        iconColor: Colors.deepPurple,
                      ),
                      const SizedBox(height: 10),
                      _InfoRow(
                        icon: Icons.calendar_today_outlined,
                        label: 'Move-in Date',
                        value: moveInDate,
                        iconColor: Colors.teal,
                      ),
                      const SizedBox(height: 10),
                      _InfoRow(
                        icon: Icons.timelapse_outlined,
                        label: 'Stay Duration',
                        value: stayDuration,
                        iconColor: Colors.blue,
                      ),
                      const SizedBox(height: 10),
                      _InfoRow(
                        icon: Icons.payment_outlined,
                        label: 'Payment Method',
                        value: paymentMethod,
                        iconColor: Colors.orange,
                      ),
                      const SizedBox(height: 10),
                      _InfoRow(
                        icon: Icons.access_time_outlined,
                        label: 'Booked On',
                        value:
                            '${createdAt.day}/${createdAt.month}/${createdAt.year}',
                        iconColor: Colors.grey,
                      ),
                    ],
                  ),
                ),

                // ---- Notes ----
                if (notes.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  _SectionCard(
                    title: 'Notes',
                    icon: Icons.notes_outlined,
                    child: Text(
                      notes,
                      style: const TextStyle(fontSize: 14, color: Colors.black87),
                    ),
                  ),
                ],

                const SizedBox(height: 24),

                // ---- Action Buttons ----
                if (status.toLowerCase() == 'pending') ...[
                  _isUpdating
                      ? const Center(
                          child: CircularProgressIndicator(
                              color: Colors.deepPurple))
                      : Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () =>
                                    _showConfirmDialog('Accept', 'Accepted'),
                                icon: const Icon(Icons.check_circle_outline,
                                    color: Colors.white),
                                label: const Text('Accept',
                                    style: TextStyle(color: Colors.white)),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.green,
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 14),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () =>
                                    _showConfirmDialog('Reject', 'Rejected'),
                                icon: const Icon(Icons.cancel_outlined,
                                    color: Colors.white),
                                label: const Text('Reject',
                                    style: TextStyle(color: Colors.white)),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.red,
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 14),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                ] else ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: statusColor.withOpacity(0.3)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(_getStatusIcon(status),
                            color: statusColor, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          'This booking has been $status',
                          style: TextStyle(
                            color: statusColor,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 20),
              ],
            ),
          );
        },
      ),
    );
  }
}

// =====================
// Section Card
// =====================
class _SectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;

  const _SectionCard({
    required this.title,
    required this.icon,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.shade200,
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: Colors.deepPurple),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.deepPurple,
                ),
              ),
            ],
          ),
          const Divider(height: 20),
          child,
        ],
      ),
    );
  }
}

// =====================
// Info Row
// =====================
class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color iconColor;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: iconColor),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
              ),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}