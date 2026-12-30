//summary cards
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class SummaryCardsWidget extends StatelessWidget {
  const SummaryCardsWidget({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Overview',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),

        // ---- Row 1: Properties & Active Rentals ----
        Row(
          children: [
            Expanded(
              child: _StatCard(
                icon: Icons.home_work_outlined,
                iconColor: Colors.deepPurple,
                bgColor: Colors.deepPurple.shade50,
                label: 'Total Properties',
                stream: FirebaseFirestore.instance
                    .collection('properties')
                    .where('landlordId', isEqualTo: uid)
                    .snapshots(),
                countField: null,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StatCard(
                icon: Icons.verified_outlined,
                iconColor: Colors.teal,
                bgColor: Colors.teal.shade50,
                label: 'Active Rentals',
                stream: FirebaseFirestore.instance
                    .collection('properties')
                    .where('landlordId', isEqualTo: uid)
                    .where('status', isEqualTo: 'Rented')
                    .snapshots(),
                countField: null,
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        // ---- Row 2: Pending Bookings & Earnings ----
        Row(
          children: [
            Expanded(
              child: _StatCard(
                icon: Icons.bookmark_outline,
                iconColor: Colors.orange,
                bgColor: Colors.orange.shade50,
                label: 'Pending Bookings',
                stream: FirebaseFirestore.instance
                    .collection('bookings')
                    .where('landlordId', isEqualTo: uid)
                    .where('status', isEqualTo: 'Pending')
                    .snapshots(),
                countField: null,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: _EarningsCard(uid: uid)),
          ],
        ),

        const SizedBox(height: 12),

        // ---- Row 3: Total Tenants & Disputes ----
        Row(
          children: [
            Expanded(
              child: _StatCard(
                icon: Icons.people_outline,
                iconColor: Colors.blue,
                bgColor: Colors.blue.shade50,
                label: 'Total Tenants',
                stream: FirebaseFirestore.instance
                    .collection('bookings')
                    .where('landlordId', isEqualTo: uid)
                    .where('status', isEqualTo: 'Accepted')
                    .snapshots(),
                countField: null,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StatCard(
                icon: Icons.report_problem_outlined,
                iconColor: Colors.red,
                bgColor: Colors.red.shade50,
                label: 'Open Disputes',
                stream: FirebaseFirestore.instance
                    .collection('complaints')
                    .where('landlordId', isEqualTo: uid)
                    .where('status', isEqualTo: 'Open')
                    .snapshots(),
                countField: null,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// =====================
// Reusable Stat Card
// =====================
class _StatCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color bgColor;
  final String label;
  final Stream<QuerySnapshot> stream;
  final String? countField;

  const _StatCard({
    required this.icon,
    required this.iconColor,
    required this.bgColor,
    required this.label,
    required this.stream,
    this.countField,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: stream,
      builder: (context, snapshot) {
        String count = '0';

        if (snapshot.connectionState == ConnectionState.waiting) {
          count = '...';
        } else if (snapshot.hasData) {
          count = snapshot.data!.docs.length.toString();
        }

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.grey.shade200,
                blurRadius: 6,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Icon
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: iconColor, size: 22),
              ),

              const SizedBox(height: 12),

              // Count
              Text(
                count,
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: iconColor,
                ),
              ),

              const SizedBox(height: 4),

              // Label
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey.shade600,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// =====================
// Earnings Card
// =====================
class _EarningsCard extends StatelessWidget {
  final String uid;

  const _EarningsCard({required this.uid});

  Future<String> _calculateEarnings() async {
    final now = DateTime.now();
    final startOfMonth = DateTime(now.year, now.month, 1);

    final snapshot = await FirebaseFirestore.instance
        .collection('transactions')
        .where('landlordId', isEqualTo: uid)
        .where('status', isEqualTo: 'Released')
        .where(
          'createdAt',
          isGreaterThanOrEqualTo: Timestamp.fromDate(startOfMonth),
        )
        .get();

    double total = 0;
    for (var doc in snapshot.docs) {
      final data = doc.data();
      final amount = data['amount'];
      if (amount != null) {
        total += double.tryParse(amount.toString()) ?? 0;
      }
    }

    if (total >= 1000) {
      return 'Rs. ${(total / 1000).toStringAsFixed(1)}k';
    }
    return 'Rs. ${total.toStringAsFixed(0)}';
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: _calculateEarnings(),
      builder: (context, snapshot) {
        final earnings = snapshot.data ?? '...';

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.grey.shade200,
                blurRadius: 6,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Icon
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.account_balance_wallet_outlined,
                  color: Colors.green,
                  size: 22,
                ),
              ),

              const SizedBox(height: 12),

              // Earnings Amount
              Text(
                earnings,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Colors.green,
                ),
              ),

              const SizedBox(height: 4),

              // Label
              Text(
                'This Month Earnings',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey.shade600,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
