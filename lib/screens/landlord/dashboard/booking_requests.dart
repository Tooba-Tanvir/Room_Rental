import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class BookingRequestsScreen extends StatefulWidget {
  const BookingRequestsScreen({Key? key}) : super(key: key);

  @override
  State<BookingRequestsScreen> createState() => _BookingRequestsScreenState();
}

class _BookingRequestsScreenState extends State<BookingRequestsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final String landlordId = FirebaseAuth.instance.currentUser!.uid;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // ══════════════════════════════════════════════════════════════
  //  ACCEPT → Step 1: Show payment details
  //           Step 2: Ask landlord receiving payment method
  //           Step 3: Release escrow
  // ══════════════════════════════════════════════════════════════
  void _acceptBooking(
    String bookingId,
    String propertyId,
    Map<String, dynamic> bookingData,
  ) async {
    // Fetch transaction details from Firestore
    final txSnap = await FirebaseFirestore.instance
        .collection('transactions')
        .where('bookingId', isEqualTo: bookingId)
        .get();

    if (!mounted) return;

    // ── Step 1: Show payment details bottom sheet ──────────────
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _PaymentDetailsSheet(
        bookingData: bookingData,
        transactionData:
            txSnap.docs.isNotEmpty ? txSnap.docs.first.data() : null,
        isAccepting: true,
      ),
    );

    if (confirmed != true || !mounted) return;

    // ── Step 2: Ask landlord for receiving payment method ──────
    final receivingDetails = await showModalBottomSheet<Map<String, String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _ReceivingPaymentMethodSheet(),
    );

    if (receivingDetails == null || !mounted) return;

    // ── Step 3: Commit to Firestore ────────────────────────────
    try {
      final batch = FirebaseFirestore.instance.batch();

      // 1. Update booking → Accepted + escrow released
      final bookingRef =
          FirebaseFirestore.instance.collection('bookings').doc(bookingId);
      batch.update(bookingRef, {
        'status': 'accepted',
        'escrowStatus': 'released',
        'landlordReceivingMethod': receivingDetails['method'],
        'landlordAccountDetails': receivingDetails['accountDetail'],
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // 2. Mark property as rented
      final propertyRef =
          FirebaseFirestore.instance.collection('properties').doc(propertyId);
      batch.update(propertyRef, {'status': 'rented'});

      await batch.commit();

      // 3. Update transaction → released (with landlord receiving info)
      for (final doc in txSnap.docs) {
        await doc.reference.update({
          'status': 'released',
          'releasedAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
          'landlordReceivingMethod': receivingDetails['method'],
          'landlordAccountDetails': receivingDetails['accountDetail'],
        });
      }

      // 4. Notify tenant
      await FirebaseFirestore.instance.collection('notifications').add({
        'userId': bookingData['tenantId'],
        'title': '🎉 Booking Accepted!',
        'body':
            'Your booking for ${bookingData['propertyTitle']} has been accepted. '
                'Escrow funds have been released. Prepare for your move-in!',
        'type': 'booking_accepted',
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '✅ Booking accepted! Funds will be sent via '
              '${receivingDetails['method']}.',
            ),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  // ══════════════════════════════════════════════════════════════
  //  REJECT → Show payment details first, then refund tenant
  // ══════════════════════════════════════════════════════════════
  void _rejectBooking(
      String bookingId, Map<String, dynamic> bookingData) async {
    final txSnap = await FirebaseFirestore.instance
        .collection('transactions')
        .where('bookingId', isEqualTo: bookingId)
        .get();

    if (!mounted) return;

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _PaymentDetailsSheet(
        bookingData: bookingData,
        transactionData:
            txSnap.docs.isNotEmpty ? txSnap.docs.first.data() : null,
        isAccepting: false,
      ),
    );

    if (confirmed != true) return;

    try {
      await FirebaseFirestore.instance
          .collection('bookings')
          .doc(bookingId)
          .update({
        'status': 'rejected',
        'escrowStatus': 'refunded',
        'updatedAt': FieldValue.serverTimestamp(),
      });

      for (final doc in txSnap.docs) {
        await doc.reference.update({
          'status': 'refunded',
          'refundedAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      await FirebaseFirestore.instance.collection('notifications').add({
        'userId': bookingData['tenantId'],
        'title': '❌ Booking Rejected',
        'body': 'Your booking for ${bookingData['propertyTitle']} was rejected. '
            'Your payment of Rs. ${bookingData['amount']} will be refunded.',
        'type': 'booking_rejected',
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Booking rejected. Tenant will be refunded.'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  void _showConfirmDialog({
    required String title,
    required String message,
    required Color confirmColor,
    required String confirmText,
    required VoidCallback onConfirm,
  }) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              onConfirm();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: confirmColor,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            child: Text(confirmText),
          ),
        ],
      ),
    );
  }

  Stream<List<QueryDocumentSnapshot>> _getBookingsStream(String status) {
    return FirebaseFirestore.instance
        .collection('bookings')
        .where('landlordId', isEqualTo: landlordId)
        .snapshots()
        .map((snapshot) => snapshot.docs.where((doc) {
              final data = doc.data() as Map<String, dynamic>;
              return (data['status'] ?? '').toString().toLowerCase() ==
                  status.toLowerCase();
            }).toList());
  }

  Stream<int> _getPendingCountStream() {
    return FirebaseFirestore.instance
        .collection('bookings')
        .where('landlordId', isEqualTo: landlordId)
        .snapshots()
        .map((snapshot) => snapshot.docs.where((doc) {
              final data = doc.data() as Map<String, dynamic>;
              return (data['status'] ?? '').toString().toLowerCase() ==
                  'pending';
            }).length);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: const Text('Booking Requests',
            style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        elevation: 0,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          tabs: [
            _TabWithBadge(
                label: 'Pending', countStream: _getPendingCountStream()),
            const Tab(text: 'Accepted'),
            const Tab(text: 'Rejected'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _BookingList(
            stream: _getBookingsStream('pending'),
            status: 'pending',
            onAccept: _acceptBooking,
            onReject: _rejectBooking,
            showConfirmDialog: _showConfirmDialog,
          ),
          _BookingList(
            stream: _getBookingsStream('accepted'),
            status: 'accepted',
            onAccept: _acceptBooking,
            onReject: _rejectBooking,
            showConfirmDialog: _showConfirmDialog,
          ),
          _BookingList(
            stream: _getBookingsStream('rejected'),
            status: 'rejected',
            onAccept: _acceptBooking,
            onReject: _rejectBooking,
            showConfirmDialog: _showConfirmDialog,
          ),
        ],
      ),
    );
  }
}

// ╔══════════════════════════════════════════════════════════════╗
// ║   NEW: RECEIVING PAYMENT METHOD BOTTOM SHEET                 ║
// ║   Shown to landlord AFTER confirming acceptance              ║
// ╚══════════════════════════════════════════════════════════════╝
class _ReceivingPaymentMethodSheet extends StatefulWidget {
  const _ReceivingPaymentMethodSheet();

  @override
  State<_ReceivingPaymentMethodSheet> createState() =>
      _ReceivingPaymentMethodSheetState();
}

class _ReceivingPaymentMethodSheetState
    extends State<_ReceivingPaymentMethodSheet> {
  String? _selectedMethod;
  final TextEditingController _accountController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;

  // ── Payment method definitions ────────────────────────────────
  final List<Map<String, dynamic>> _methods = [
    {
      'id': 'JazzCash',
      'label': 'JazzCash',
      'icon': Icons.phone_android,
      'color': Color(0xFFE91E63),
      'hint': 'Enter JazzCash mobile number',
      'prefix': '+92',
    },
    {
      'id': 'EasyPaisa',
      'label': 'EasyPaisa',
      'icon': Icons.account_balance_wallet,
      'color': Color(0xFF4CAF50),
      'hint': 'Enter EasyPaisa mobile number',
      'prefix': '+92',
    },
    {
      'id': 'Bank Transfer',
      'label': 'Bank Transfer',
      'icon': Icons.account_balance,
      'color': Color(0xFF1565C0),
      'hint': 'Enter IBAN / Account Number',
      'prefix': 'PK',
    },
    {
      'id': 'Cash',
      'label': 'Cash',
      'icon': Icons.payments_outlined,
      'color': Color(0xFF795548),
      'hint': 'No account needed',
      'prefix': '',
    },
  ];

  Map<String, dynamic> get _selectedMethodData =>
      _methods.firstWhere((m) => m['id'] == _selectedMethod,
          orElse: () => _methods.first);

  bool get _needsAccountDetail =>
      _selectedMethod != null && _selectedMethod != 'Cash';

  void _submit() {
    if (_selectedMethod == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a payment method.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    if (_needsAccountDetail) {
      if (!(_formKey.currentState?.validate() ?? false)) return;
    }

    setState(() => _isLoading = true);

    Future.delayed(const Duration(milliseconds: 400), () {
      if (!mounted) return;
      Navigator.pop(context, {
        'method': _selectedMethod!,
        'accountDetail': _needsAccountDetail
            ? _accountController.text.trim()
            : 'Cash – no account required',
      });
    });
  }

  @override
  void dispose() {
    _accountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return DraggableScrollableSheet(
      initialChildSize: 0.72,
      maxChildSize: 0.95,
      minChildSize: 0.5,
      builder: (_, controller) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          children: [
            // ─── Handle ──────────────────────────────────────────
            Container(
              margin: const EdgeInsets.only(top: 12),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),

            Expanded(
              child: ListView(
                controller: controller,
                padding: EdgeInsets.fromLTRB(20, 16, 20, bottomInset + 20),
                children: [
                  // ─── Header ────────────────────────────────────
                  Row(children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.deepPurple.shade50,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.account_balance_wallet_outlined,
                          color: Colors.deepPurple, size: 26),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'How do you want to receive funds?',
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Select your preferred payment method to receive escrow funds.',
                            style: TextStyle(
                                fontSize: 12, color: Colors.grey.shade600),
                          ),
                        ],
                      ),
                    ),
                  ]),

                  const SizedBox(height: 20),
                  const Text(
                    'Select Payment Method',
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87),
                  ),
                  const SizedBox(height: 12),

                  // ─── Method Cards ───────────────────────────────
                  ...List.generate(_methods.length, (i) {
                    final m = _methods[i];
                    final isSelected = _selectedMethod == m['id'];
                    final color = m['color'] as Color;

                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          _selectedMethod = m['id'] as String;
                          _accountController.clear();
                        });
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? color.withOpacity(0.08)
                              : Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isSelected ? color : Colors.grey.shade200,
                            width: isSelected ? 2 : 1,
                          ),
                        ),
                        child: Row(children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? color.withOpacity(0.15)
                                  : Colors.grey.shade100,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              m['icon'] as IconData,
                              color: isSelected ? color : Colors.grey,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              m['label'] as String,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: isSelected ? color : Colors.black87,
                              ),
                            ),
                          ),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                  color:
                                      isSelected ? color : Colors.grey.shade400,
                                  width: 2),
                              color: isSelected ? color : Colors.transparent,
                            ),
                            child: isSelected
                                ? const Icon(Icons.check,
                                    color: Colors.white, size: 13)
                                : null,
                          ),
                        ]),
                      ),
                    );
                  }),

                  // ─── Account Detail Input ───────────────────────
                  AnimatedSize(
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeInOut,
                    child: _needsAccountDetail
                        ? Padding(
                            padding: const EdgeInsets.only(top: 4, bottom: 4),
                            child: Form(
                              key: _formKey,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const SizedBox(height: 4),
                                  Text(
                                    _selectedMethodData['hint'] as String,
                                    style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.black87),
                                  ),
                                  const SizedBox(height: 8),
                                  TextFormField(
                                    controller: _accountController,
                                    keyboardType:
                                        _selectedMethod == 'Bank Transfer'
                                            ? TextInputType.text
                                            : TextInputType.phone,
                                    decoration: InputDecoration(
                                      hintText:
                                          _selectedMethodData['hint'] as String,
                                      prefixText: (_selectedMethodData['prefix']
                                                  as String)
                                              .isNotEmpty
                                          ? '${_selectedMethodData['prefix']} '
                                          : null,
                                      prefixStyle: TextStyle(
                                          color: _selectedMethodData['color']
                                              as Color,
                                          fontWeight: FontWeight.bold),
                                      filled: true,
                                      fillColor: Colors.grey.shade50,
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                              horizontal: 14, vertical: 14),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: BorderSide(
                                            color: Colors.grey.shade300),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: BorderSide(
                                            color: Colors.grey.shade300),
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: BorderSide(
                                          color: _selectedMethodData['color']
                                              as Color,
                                          width: 2,
                                        ),
                                      ),
                                      errorBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide:
                                            const BorderSide(color: Colors.red),
                                      ),
                                    ),
                                    validator: (val) {
                                      if (val == null || val.trim().isEmpty) {
                                        return 'Please enter your account detail';
                                      }
                                      if (_selectedMethod != 'Bank Transfer' &&
                                          val.trim().length < 10) {
                                        return 'Enter a valid number';
                                      }
                                      return null;
                                    },
                                  ),
                                ],
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),

                  const SizedBox(height: 20),

                  // ─── Info Banner ────────────────────────────────
                  if (_selectedMethod != null)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.deepPurple.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.deepPurple.shade100),
                      ),
                      child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.info_outline,
                                color: Colors.deepPurple, size: 16),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _selectedMethod == 'Cash'
                                    ? 'You have selected Cash. Our team will coordinate the payment handover with you directly.'
                                    : 'Escrow funds will be transferred to your $_selectedMethod account within 1–2 business days after confirmation.',
                                style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.deepPurple.shade700,
                                    height: 1.5),
                              ),
                            ),
                          ]),
                    ),

                  const SizedBox(height: 24),

                  // ─── Action Buttons ─────────────────────────────
                  Row(children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context, null),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.grey,
                          side: BorderSide(color: Colors.grey.shade300),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text('Cancel',
                            style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton.icon(
                        onPressed: _isLoading ? null : _submit,
                        icon: _isLoading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(Icons.check_circle_outline, size: 18),
                        label: Text(
                          _isLoading ? 'Processing...' : 'Confirm & Proceed',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.deepPurple,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                  ]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ╔══════════════════════════════════════════════════════════════╗
// ║         PAYMENT DETAILS BOTTOM SHEET                         ║
// ║  Shown to landlord before Accept OR Reject                   ║
// ╚══════════════════════════════════════════════════════════════╝
class _PaymentDetailsSheet extends StatelessWidget {
  final Map<String, dynamic> bookingData;
  final Map<String, dynamic>? transactionData;
  final bool isAccepting;

  const _PaymentDetailsSheet({
    required this.bookingData,
    required this.transactionData,
    required this.isAccepting,
  });

  @override
  Widget build(BuildContext context) {
    final amount = bookingData['amount'] ?? '0';
    final totalAmount = (int.tryParse(amount) ?? 0) * 2 + 500;
    final tenantName = bookingData['tenantName'] ?? 'Tenant';
    final propertyTitle = bookingData['propertyTitle'] ?? '';
    final moveInDate = bookingData['moveInDate'] ?? '';
    final paymentMethod = transactionData?['paymentMethod'] ??
        bookingData['paymentMethod'] ??
        'N/A';
    final refNumber = transactionData?['referenceNumber'] ?? 'N/A';
    final txStatus = transactionData?['status'] ?? 'held_in_escrow';
    final paidOn = transactionData?['createdAt'] != null
        ? (transactionData!['createdAt'] as Timestamp).toDate()
        : null;

    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      minChildSize: 0.5,
      builder: (_, controller) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          children: [
            Container(
              margin: const EdgeInsets.only(top: 12),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Expanded(
              child: ListView(
                controller: controller,
                padding: const EdgeInsets.all(20),
                children: [
                  Row(children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isAccepting
                            ? Colors.green.shade50
                            : Colors.red.shade50,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        isAccepting
                            ? Icons.account_balance_wallet_outlined
                            : Icons.replay_outlined,
                        color: isAccepting ? Colors.green : Colors.red,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isAccepting
                                ? 'Release Escrow Funds'
                                : 'Refund to Tenant',
                            style: const TextStyle(
                                fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isAccepting
                                ? 'Review details, then choose how to receive payment.'
                                : 'Full amount will be refunded to the tenant.',
                            style: TextStyle(
                                fontSize: 12, color: Colors.grey.shade600),
                          ),
                        ],
                      ),
                    ),
                  ]),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: isAccepting
                            ? [Colors.green.shade400, Colors.green.shade700]
                            : [Colors.red.shade400, Colors.red.shade700],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(children: [
                      Text(
                        isAccepting
                            ? 'You will receive'
                            : 'Tenant will be refunded',
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 13),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Rs. $totalAmount',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 32,
                            fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.lock_outline,
                                color: Colors.white, size: 14),
                            const SizedBox(width: 6),
                            Text(
                              txStatus == 'held_in_escrow'
                                  ? 'Currently Held in Escrow'
                                  : txStatus,
                              style: const TextStyle(
                                  color: Colors.white, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 20),
                  const _SheetSectionTitle(title: 'Booking Information'),
                  const SizedBox(height: 10),
                  _SheetInfoCard(children: [
                    _SheetRow(
                        icon: Icons.person_outline,
                        label: 'Tenant',
                        value: tenantName),
                    const Divider(height: 20),
                    _SheetRow(
                        icon: Icons.home_outlined,
                        label: 'Property',
                        value: propertyTitle),
                    const Divider(height: 20),
                    _SheetRow(
                        icon: Icons.calendar_today_outlined,
                        label: 'Move-in',
                        value: moveInDate),
                    const Divider(height: 20),
                    _SheetRow(
                        icon: Icons.account_balance_wallet_outlined,
                        label: 'Monthly Rent',
                        value: 'Rs. $amount'),
                  ]),
                  const SizedBox(height: 16),
                  const _SheetSectionTitle(title: 'Payment Breakdown'),
                  const SizedBox(height: 10),
                  _SheetInfoCard(children: [
                    _SheetPriceRow(
                        label: 'Monthly Rent',
                        value: 'Rs. $amount',
                        isBold: false),
                    const Divider(height: 20),
                    _SheetPriceRow(
                        label: 'Security Deposit',
                        value: 'Rs. 10000',
                        isBold: false),
                    const Divider(height: 20),
                    _SheetPriceRow(
                        label: 'Platform Fee', value: 'Rs. 100', isBold: false),
                    const Divider(height: 20),
                    _SheetPriceRow(
                        label: 'Total',
                        value: 'Rs. $totalAmount',
                        isBold: true),
                  ]),
                  const SizedBox(height: 16),
                  const _SheetSectionTitle(title: 'Transaction Details'),
                  const SizedBox(height: 10),
                  _SheetInfoCard(children: [
                    _SheetRow(
                        icon: Icons.payment_outlined,
                        label: 'Method',
                        value: paymentMethod),
                    const Divider(height: 20),
                    _SheetRow(
                        icon: Icons.confirmation_num_outlined,
                        label: 'Reference',
                        value: refNumber),
                    if (paidOn != null) ...[
                      const Divider(height: 20),
                      _SheetRow(
                          icon: Icons.access_time,
                          label: 'Paid On',
                          value:
                              '${paidOn.day}/${paidOn.month}/${paidOn.year}'),
                    ],
                  ]),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isAccepting
                          ? Colors.green.shade50
                          : Colors.red.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: isAccepting
                              ? Colors.green.shade200
                              : Colors.red.shade200),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          isAccepting
                              ? Icons.check_circle_outline
                              : Icons.info_outline,
                          color: isAccepting ? Colors.green : Colors.red,
                          size: 18,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            isAccepting
                                ? 'By accepting, you will be asked to select your preferred '
                                    'payment method to receive Rs. $totalAmount from escrow. '
                                    'The property will be marked as Rented.'
                                : 'By rejecting, Rs. $totalAmount will be fully '
                                    'refunded to the tenant. This action cannot be undone.',
                            style: TextStyle(
                              fontSize: 12,
                              color: isAccepting
                                  ? Colors.green.shade800
                                  : Colors.red.shade800,
                              height: 1.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context, false),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.grey,
                          side: BorderSide(color: Colors.grey.shade300),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text('Cancel',
                            style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton.icon(
                        onPressed: () => Navigator.pop(context, true),
                        icon: Icon(
                          isAccepting
                              ? Icons.arrow_forward_ios
                              : Icons.replay_outlined,
                          size: 16,
                        ),
                        label: Text(
                          isAccepting
                              ? 'Next: Choose Payout Method'
                              : 'Confirm & Refund Tenant',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor:
                              isAccepting ? Colors.green : Colors.red,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════
//  SMALL HELPER WIDGETS FOR BOTTOM SHEET
// ══════════════════════════════════════════════════════════════

class _SheetSectionTitle extends StatelessWidget {
  final String title;
  const _SheetSectionTitle({required this.title});
  @override
  Widget build(BuildContext context) => Text(title,
      style: const TextStyle(
          fontSize: 15, fontWeight: FontWeight.bold, color: Colors.black87));
}

class _SheetInfoCard extends StatelessWidget {
  final List<Widget> children;
  const _SheetInfoCard({required this.children});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
                color: Colors.grey.shade200,
                blurRadius: 8,
                offset: const Offset(0, 3))
          ],
        ),
        child: Column(children: children),
      );
}

class _SheetRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _SheetRow(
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
            child: Text(value.isEmpty ? 'N/A' : value,
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87),
                overflow: TextOverflow.ellipsis)),
      ]);
}

class _SheetPriceRow extends StatelessWidget {
  final String label;
  final String value;
  final bool isBold;
  const _SheetPriceRow(
      {required this.label, required this.value, required this.isBold});
  @override
  Widget build(BuildContext context) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: isBold ? 14 : 13,
                  fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
                  color: isBold ? Colors.black87 : Colors.grey)),
          Text(value,
              style: TextStyle(
                  fontSize: isBold ? 15 : 13,
                  fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
                  color: isBold ? Colors.deepPurple : Colors.black87)),
        ],
      );
}

// ══════════════════════════════════════════════════════════════
//  TAB WITH BADGE
// ══════════════════════════════════════════════════════════════
class _TabWithBadge extends StatelessWidget {
  final String label;
  final Stream<int> countStream;

  const _TabWithBadge({required this.label, required this.countStream});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<int>(
      stream: countStream,
      builder: (context, snapshot) {
        final count = snapshot.data ?? 0;
        return Tab(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label),
              if (count > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                      color: Colors.red,
                      borderRadius: BorderRadius.circular(10)),
                  child: Text('$count',
                      style: const TextStyle(
                          fontSize: 10,
                          color: Colors.white,
                          fontWeight: FontWeight.bold)),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

// ══════════════════════════════════════════════════════════════
//  BOOKING LIST
// ══════════════════════════════════════════════════════════════
class _BookingList extends StatelessWidget {
  final Stream<List<QueryDocumentSnapshot>> stream;
  final String status;
  final Function(String, String, Map<String, dynamic>) onAccept;
  final Function(String, Map<String, dynamic>) onReject;
  final Function(
      {required String title,
      required String message,
      required Color confirmColor,
      required String confirmText,
      required VoidCallback onConfirm}) showConfirmDialog;

  const _BookingList({
    required this.stream,
    required this.status,
    required this.onAccept,
    required this.onReject,
    required this.showConfirmDialog,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<QueryDocumentSnapshot>>(
      stream: stream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting ||
            snapshot.connectionState == ConnectionState.none) {
          return const Center(
              child: CircularProgressIndicator(color: Colors.deepPurple));
        }
        if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
        }
        final docs = snapshot.data ?? [];
        if (docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.bookmark_outline,
                    size: 80, color: Colors.grey.shade300),
                const SizedBox(height: 16),
                Text('No $status bookings',
                    style: TextStyle(
                        fontSize: 18,
                        color: Colors.grey.shade500,
                        fontWeight: FontWeight.w500)),
              ],
            ),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final doc = docs[index];
            final data = doc.data() as Map<String, dynamic>;
            return _BookingCard(
              docId: doc.id,
              data: data,
              status: status,
              onAccept: onAccept,
              onReject: onReject,
              showConfirmDialog: showConfirmDialog,
            );
          },
        );
      },
    );
  }
}

// ══════════════════════════════════════════════════════════════
//  BOOKING CARD
// ══════════════════════════════════════════════════════════════
class _BookingCard extends StatelessWidget {
  final String docId;
  final Map<String, dynamic> data;
  final String status;
  final Function(String, String, Map<String, dynamic>) onAccept;
  final Function(String, Map<String, dynamic>) onReject;
  final Function(
      {required String title,
      required String message,
      required Color confirmColor,
      required String confirmText,
      required VoidCallback onConfirm}) showConfirmDialog;

  const _BookingCard({
    required this.docId,
    required this.data,
    required this.status,
    required this.onAccept,
    required this.onReject,
    required this.showConfirmDialog,
  });

  @override
  Widget build(BuildContext context) {
    final tenantName = data['tenantName'] ?? 'Unknown Tenant';
    final tenantImage = data['tenantImage'] ?? '';
    final propertyTitle = data['propertyTitle'] ?? 'Unknown Property';
    final propertyId = data['propertyId'] ?? '';
    final amount = data['amount'] ?? '0';
    final moveInDate = data['moveInDate'] ?? 'Not specified';
    final message = data['message'] ?? '';
    final escrowStatus = data['escrowStatus'] ?? 'held_in_escrow';
    final receivingMethod = data['landlordReceivingMethod'] ?? '';
    final createdAt = data['createdAt'] != null
        ? (data['createdAt'] as Timestamp).toDate()
        : DateTime.now();

    Color escrowColor;
    String escrowLabel;
    IconData escrowIcon;
    switch (escrowStatus) {
      case 'released':
        escrowColor = Colors.green;
        escrowLabel = '✓ Funds Released';
        escrowIcon = Icons.check_circle_outline;
        break;
      case 'refunded':
        escrowColor = Colors.red;
        escrowLabel = '↩ Refunded';
        escrowIcon = Icons.replay_outlined;
        break;
      default:
        escrowColor = Colors.blue;
        escrowLabel = '🔒 In Escrow';
        escrowIcon = Icons.lock_outline;
    }

    return Container(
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
            color: status == 'pending'
                ? Colors.orange
                : status == 'accepted'
                    ? Colors.green
                    : Colors.red,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(14),
          child: Column(children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: Colors.deepPurple.shade100,
                backgroundImage:
                    tenantImage.isNotEmpty ? NetworkImage(tenantImage) : null,
                child: tenantImage.isEmpty
                    ? const Icon(Icons.person,
                        color: Colors.deepPurple, size: 28)
                    : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tenantName,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 2),
                    Row(children: [
                      const Icon(Icons.home_outlined,
                          size: 13, color: Colors.grey),
                      const SizedBox(width: 4),
                      Expanded(
                          child: Text(propertyTitle,
                              style: const TextStyle(
                                  fontSize: 13, color: Colors.grey),
                              overflow: TextOverflow.ellipsis)),
                    ]),
                    Row(children: [
                      const Icon(Icons.calendar_today_outlined,
                          size: 13, color: Colors.grey),
                      const SizedBox(width: 4),
                      Text('Move in: $moveInDate',
                          style: const TextStyle(
                              fontSize: 13, color: Colors.grey)),
                    ]),
                  ],
                ),
              ),
              Text('${createdAt.day}/${createdAt.month}/${createdAt.year}',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade400)),
            ]),

            const SizedBox(height: 12),

            Row(children: [
              Expanded(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                      color: Colors.deepPurple.shade50,
                      borderRadius: BorderRadius.circular(10)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Rental Amount',
                          style: TextStyle(
                              fontSize: 11, color: Colors.deepPurple)),
                      Text('Rs. $amount/mo',
                          style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Colors.deepPurple)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                decoration: BoxDecoration(
                    color: escrowColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: escrowColor)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(escrowIcon, size: 14, color: escrowColor),
                  const SizedBox(width: 6),
                  Text(escrowLabel,
                      style: TextStyle(
                          fontSize: 12,
                          color: escrowColor,
                          fontWeight: FontWeight.bold)),
                ]),
              ),
            ]),

            // ─── Show receiving method if accepted ──────────────
            if (status == 'accepted' && receivingMethod.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.deepPurple.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.deepPurple.shade100),
                ),
                child: Row(children: [
                  const Icon(Icons.account_balance_wallet_outlined,
                      size: 15, color: Colors.deepPurple),
                  const SizedBox(width: 8),
                  Text(
                    'Payout via: ',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                  Text(
                    receivingMethod,
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.deepPurple),
                  ),
                  const SizedBox(width: 4),
                  const Text('(',
                      style: TextStyle(fontSize: 12, color: Colors.grey)),
                  Expanded(
                    child: Text(
                      data['landlordAccountDetails'] ?? '',
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const Text(')',
                      style: TextStyle(fontSize: 12, color: Colors.grey)),
                ]),
              ),
            ],

            if (message.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.grey.shade200)),
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.format_quote,
                          size: 16, color: Colors.grey),
                      const SizedBox(width: 6),
                      Expanded(
                          child: Text(message,
                              style: const TextStyle(
                                  fontSize: 13, color: Colors.grey))),
                    ]),
              ),
            ],

            const SizedBox(height: 12),

            if (status == 'pending') ...[
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _showTenantProfileDialog(context, data),
                    icon: const Icon(Icons.person_outline, size: 16),
                    label: const Text('Profile'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.deepPurple,
                      side: const BorderSide(color: Colors.deepPurple),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => onReject(docId, data),
                    icon: const Icon(Icons.close, size: 16),
                    label: const Text('Reject'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                      side: const BorderSide(color: Colors.red),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => onAccept(docId, propertyId, data),
                    icon: const Icon(Icons.check, size: 16),
                    label: const Text('Accept'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ),
              ]),
            ],

            if (status != 'pending') ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: status == 'accepted'
                      ? Colors.green.shade50
                      : Colors.red.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                      color: status == 'accepted' ? Colors.green : Colors.red),
                ),
                child:
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(status == 'accepted' ? Icons.check_circle : Icons.cancel,
                      color: status == 'accepted' ? Colors.green : Colors.red,
                      size: 16),
                  const SizedBox(width: 6),
                  Text(
                    status == 'accepted'
                        ? 'Accepted — Escrow Released to You'
                        : 'Rejected — Tenant Refunded',
                    style: TextStyle(
                        color: status == 'accepted' ? Colors.green : Colors.red,
                        fontWeight: FontWeight.bold,
                        fontSize: 13),
                  ),
                ]),
              ),
            ],
          ]),
        ),
      ]),
    );
  }

  void _showTenantProfileDialog(
      BuildContext context, Map<String, dynamic> data) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Tenant Profile'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          CircleAvatar(
            radius: 40,
            backgroundColor: Colors.deepPurple.shade100,
            backgroundImage:
                data['tenantImage'] != null && data['tenantImage'].isNotEmpty
                    ? NetworkImage(data['tenantImage'])
                    : null,
            child: data['tenantImage'] == null || data['tenantImage'].isEmpty
                ? const Icon(Icons.person, color: Colors.deepPurple, size: 40)
                : null,
          ),
          const SizedBox(height: 12),
          Text(data['tenantName'] ?? 'Unknown',
              style:
                  const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(data['tenantEmail'] ?? '',
              style: const TextStyle(fontSize: 13, color: Colors.grey)),
          const SizedBox(height: 4),
          Text(data['tenantPhone'] ?? '',
              style: const TextStyle(fontSize: 13, color: Colors.grey)),
          const SizedBox(height: 12),
          if (data['tenantOccupation'] != null)
            _ProfileRow(
                icon: Icons.work_outline, label: data['tenantOccupation']),
          if (data['tenantLifestyle'] != null)
            _ProfileRow(
                icon: Icons.favorite_outline, label: data['tenantLifestyle']),
          if (data['tenantCnic'] != null)
            _ProfileRow(icon: Icons.badge_outlined, label: data['tenantCnic']),
        ]),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.deepPurple,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8))),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

class _ProfileRow extends StatelessWidget {
  final IconData icon;
  final String label;
  const _ProfileRow({required this.icon, required this.label});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Icon(icon, size: 16, color: Colors.deepPurple),
          const SizedBox(width: 8),
          Text(label, style: const TextStyle(fontSize: 13, color: Colors.grey)),
        ]),
      );
}
