//escrow payment
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class EscrowPaymentsScreen extends StatefulWidget {
  const EscrowPaymentsScreen({Key? key}) : super(key: key);

  @override
  State<EscrowPaymentsScreen> createState() => _EscrowPaymentsScreenState();
}

class _EscrowPaymentsScreenState extends State<EscrowPaymentsScreen>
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

  // ---- Request Refund ----
  void _requestRefund(String transactionId) async {
    await FirebaseFirestore.instance
        .collection('transactions')
        .doc(transactionId)
        .update({
          'status': 'Refund Requested',
          'updatedAt': FieldValue.serverTimestamp(),
        });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Refund request submitted to admin'),
        backgroundColor: Colors.orange,
      ),
    );
  }

  // ---- Confirm Dialog ----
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
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: Text(confirmText),
          ),
        ],
      ),
    );
  }

  // ---- Calculate Total Earnings ----
  Future<Map<String, double>> _calculateEarnings() async {
    final now = DateTime.now();
    final startOfMonth = DateTime(now.year, now.month, 1);

    final allReleased = await FirebaseFirestore.instance
        .collection('transactions')
        .where('landlordId', isEqualTo: landlordId)
        .where('status', isEqualTo: 'Released')
        .get();

    final thisMonth = await FirebaseFirestore.instance
        .collection('transactions')
        .where('landlordId', isEqualTo: landlordId)
        .where('status', isEqualTo: 'Released')
        .where(
          'createdAt',
          isGreaterThanOrEqualTo: Timestamp.fromDate(startOfMonth),
        )
        .get();

    final pending = await FirebaseFirestore.instance
        .collection('transactions')
        .where('landlordId', isEqualTo: landlordId)
        .where('status', isEqualTo: 'Pending')
        .get();

    double totalEarnings = 0;
    for (var doc in allReleased.docs) {
      totalEarnings += double.tryParse(doc['amount'].toString()) ?? 0;
    }

    double monthEarnings = 0;
    for (var doc in thisMonth.docs) {
      monthEarnings += double.tryParse(doc['amount'].toString()) ?? 0;
    }

    double pendingAmount = 0;
    for (var doc in pending.docs) {
      pendingAmount += double.tryParse(doc['amount'].toString()) ?? 0;
    }

    return {
      'total': totalEarnings,
      'month': monthEarnings,
      'pending': pendingAmount,
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: const Text(
          'Escrow & Payments',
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
          tabs: const [
            Tab(text: 'All'),
            Tab(text: 'Pending'),
            Tab(text: 'Released'),
          ],
        ),
      ),
      body: Column(
        children: [
          // ---- Earnings Summary ----
          FutureBuilder<Map<String, double>>(
            future: _calculateEarnings(),
            builder: (context, snapshot) {
              final total = snapshot.data?['total'] ?? 0;
              final month = snapshot.data?['month'] ?? 0;
              final pending = snapshot.data?['pending'] ?? 0;

              return Container(
                color: Colors.deepPurple,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                child: Row(
                  children: [
                    Expanded(
                      child: _EarningsTile(
                        label: 'Total Earnings',
                        amount: total,
                        icon: Icons.account_balance_wallet,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _EarningsTile(
                        label: 'This Month',
                        amount: month,
                        icon: Icons.calendar_today,
                        color: Colors.greenAccent,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _EarningsTile(
                        label: 'Pending',
                        amount: pending,
                        icon: Icons.pending_outlined,
                        color: Colors.amberAccent,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),

          // ---- Transaction Lists ----
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                // All Transactions
                _TransactionList(
                  stream: FirebaseFirestore.instance
                      .collection('transactions')
                      .where('landlordId', isEqualTo: landlordId)
                      .orderBy('createdAt', descending: true)
                      .snapshots(),
                  onRefund: _requestRefund,
                  showConfirmDialog: _showConfirmDialog,
                ),

                // Pending
                _TransactionList(
                  stream: FirebaseFirestore.instance
                      .collection('transactions')
                      .where('landlordId', isEqualTo: landlordId)
                      .where('status', isEqualTo: 'Pending')
                      .orderBy('createdAt', descending: true)
                      .snapshots(),
                  onRefund: _requestRefund,
                  showConfirmDialog: _showConfirmDialog,
                ),

                // Released
                _TransactionList(
                  stream: FirebaseFirestore.instance
                      .collection('transactions')
                      .where('landlordId', isEqualTo: landlordId)
                      .where('status', isEqualTo: 'Released')
                      .orderBy('createdAt', descending: true)
                      .snapshots(),
                  onRefund: _requestRefund,
                  showConfirmDialog: _showConfirmDialog,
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
// Earnings Tile
// =====================
class _EarningsTile extends StatelessWidget {
  final String label;
  final double amount;
  final IconData icon;
  final Color color;

  const _EarningsTile({
    required this.label,
    required this.amount,
    required this.icon,
    required this.color,
  });

  String _formatAmount(double amount) {
    if (amount >= 1000000) {
      return 'Rs. ${(amount / 1000000).toStringAsFixed(1)}M';
    } else if (amount >= 1000) {
      return 'Rs. ${(amount / 1000).toStringAsFixed(1)}k';
    }
    return 'Rs. ${amount.toStringAsFixed(0)}';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.15),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 6),
          Text(
            _formatAmount(amount),
            style: TextStyle(
              color: color,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 10),
          ),
        ],
      ),
    );
  }
}

// =====================
// Transaction List
// =====================
class _TransactionList extends StatelessWidget {
  final Stream<QuerySnapshot> stream;
  final Function(String) onRefund;
  final Function({
    required String title,
    required String message,
    required Color confirmColor,
    required String confirmText,
    required VoidCallback onConfirm,
  })
  showConfirmDialog;

  const _TransactionList({
    required this.stream,
    required this.onRefund,
    required this.showConfirmDialog,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: stream,
      builder: (context, snapshot) {
        // Loading
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: Colors.deepPurple),
          );
        }

        // Error
        if (snapshot.hasError) {
          return const Center(child: Text('Something went wrong.'));
        }

        // Empty
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.receipt_long_outlined,
                  size: 80,
                  color: Colors.grey.shade300,
                ),
                const SizedBox(height: 16),
                Text(
                  'No transactions found',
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

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: snapshot.data!.docs.length,
          itemBuilder: (context, index) {
            final doc = snapshot.data!.docs[index];
            final data = doc.data() as Map<String, dynamic>;

            return _TransactionCard(
              docId: doc.id,
              data: data,
              onRefund: onRefund,
              showConfirmDialog: showConfirmDialog,
            );
          },
        );
      },
    );
  }
}

// =====================
// Transaction Card
// =====================
class _TransactionCard extends StatelessWidget {
  final String docId;
  final Map<String, dynamic> data;
  final Function(String) onRefund;
  final Function({
    required String title,
    required String message,
    required Color confirmColor,
    required String confirmText,
    required VoidCallback onConfirm,
  })
  showConfirmDialog;

  const _TransactionCard({
    required this.docId,
    required this.data,
    required this.onRefund,
    required this.showConfirmDialog,
  });

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'released':
        return Colors.green;
      case 'pending':
        return Colors.orange;
      case 'refunded':
        return Colors.red;
      case 'refund requested':
        return Colors.deepOrange;
      case 'held':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  IconData _getStatusIcon(String status) {
    switch (status.toLowerCase()) {
      case 'released':
        return Icons.check_circle_outline;
      case 'pending':
        return Icons.pending_outlined;
      case 'refunded':
        return Icons.money_off_outlined;
      case 'refund requested':
        return Icons.request_page_outlined;
      case 'held':
        return Icons.lock_outline;
      default:
        return Icons.help_outline;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tenantName = data['tenantName'] ?? 'Unknown Tenant';
    final propertyTitle = data['propertyTitle'] ?? 'Unknown Property';
    final amount = data['amount'] ?? '0';
    final status = data['status'] ?? 'Pending';
    final paymentMethod = data['paymentMethod'] ?? 'Escrow';
    final transactionId = data['transactionId'] ?? docId;
    final createdAt = data['createdAt'] != null
        ? (data['createdAt'] as Timestamp).toDate()
        : DateTime.now();

    final statusColor = _getStatusColor(status);

    return Container(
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
          // ---- Top Color Bar ----
          Container(
            height: 4,
            decoration: BoxDecoration(
              color: statusColor,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(16),
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                // ---- Header Row ----
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Amount
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Rs. $amount',
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: Colors.deepPurple,
                          ),
                        ),
                        Text(
                          paymentMethod,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade500,
                          ),
                        ),
                      ],
                    ),

                    // Status Badge
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: statusColor),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _getStatusIcon(status),
                            size: 14,
                            color: statusColor,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            status,
                            style: TextStyle(
                              fontSize: 12,
                              color: statusColor,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 14),
                const Divider(height: 1),
                const SizedBox(height: 14),

                // ---- Details ----
                _TxRow(
                  icon: Icons.person_outline,
                  label: 'Tenant',
                  value: tenantName,
                ),
                const SizedBox(height: 8),
                _TxRow(
                  icon: Icons.home_outlined,
                  label: 'Property',
                  value: propertyTitle,
                ),
                const SizedBox(height: 8),
                _TxRow(
                  icon: Icons.receipt_outlined,
                  label: 'Transaction ID',
                  value: transactionId,
                ),
                const SizedBox(height: 8),
                _TxRow(
                  icon: Icons.calendar_today_outlined,
                  label: 'Date',
                  value:
                      '${createdAt.day}/${createdAt.month}/${createdAt.year}  ${createdAt.hour}:${createdAt.minute.toString().padLeft(2, '0')}',
                ),

                // ---- Refund Button ----
                if (status == 'Released') ...[
                  const SizedBox(height: 14),
                  const Divider(height: 1),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        showConfirmDialog(
                          title: 'Request Refund',
                          message:
                              'Are you sure you want to request a refund for this transaction? Admin will review your request.',
                          confirmColor: Colors.orange,
                          confirmText: 'Request',
                          onConfirm: () => onRefund(docId),
                        );
                      },
                      icon: const Icon(Icons.money_off_outlined, size: 16),
                      label: const Text('Request Refund'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.orange,
                        side: const BorderSide(color: Colors.orange),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                ],

                // ---- Pending Info ----
                if (status == 'Pending') ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.orange.shade200),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          color: Colors.orange.shade700,
                          size: 16,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Payment is held in escrow and will be released once booking is confirmed.',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.orange.shade700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // ---- Held Info ----
                if (status == 'Held') ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.blue.shade200),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.lock_outline,
                          color: Colors.blue.shade700,
                          size: 16,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Payment is currently frozen by admin due to an active dispute.',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.blue.shade700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// =====================
// Transaction Row
// =====================
class _TxRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _TxRow({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: Colors.deepPurple),
        const SizedBox(width: 8),
        Text(
          '$label: ',
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Colors.grey,
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontSize: 13, color: Colors.black87),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
