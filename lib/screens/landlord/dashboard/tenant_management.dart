//tenant management
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class TenantManagementScreen extends StatefulWidget {
  const TenantManagementScreen({Key? key}) : super(key: key);

  @override
  State<TenantManagementScreen> createState() => _TenantManagementScreenState();
}

class _TenantManagementScreenState extends State<TenantManagementScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final String landlordId = FirebaseAuth.instance.currentUser!.uid;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // ---- Mark as Moved Out ----
  void _markAsMovedOut(String bookingId, String propertyId) async {
    final batch = FirebaseFirestore.instance.batch();

    final bookingRef = FirebaseFirestore.instance
        .collection('bookings')
        .doc(bookingId);
    batch.update(bookingRef, {
      'tenantStatus': 'Moved Out',
      'moveOutDate': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    // Set property back to Available
    final propertyRef = FirebaseFirestore.instance
        .collection('properties')
        .doc(propertyId);
    batch.update(propertyRef, {'status': 'Available'});

    await batch.commit();

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Tenant marked as moved out'),
        backgroundColor: Colors.orange,
      ),
    );
  }

  // ---- Initiate Eviction ----
  void _initiateEviction(String bookingId) async {
    await FirebaseFirestore.instance
        .collection('bookings')
        .doc(bookingId)
        .update({
          'tenantStatus': 'Eviction Initiated',
          'updatedAt': FieldValue.serverTimestamp(),
        });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Eviction initiated. Admin has been notified.'),
        backgroundColor: Colors.red,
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: const Text(
          'Tenant Management',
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
            Tab(text: 'Current Tenants'),
            Tab(text: 'Past Tenants'),
          ],
        ),
      ),
      body: Column(
        children: [
          // ---- Search Bar ----
          Container(
            color: Colors.white,
            padding: const EdgeInsets.all(12),
            child: TextField(
              onChanged: (value) =>
                  setState(() => _searchQuery = value.toLowerCase()),
              decoration: InputDecoration(
                hintText: 'Search tenants...',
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
                // Current Tenants
                _TenantList(
                  stream: FirebaseFirestore.instance
                      .collection('bookings')
                      .where('landlordId', isEqualTo: landlordId)
                      .where('status', isEqualTo: 'Accepted')
                      .where('tenantStatus', isEqualTo: 'Active')
                      .snapshots(),
                  searchQuery: _searchQuery,
                  isCurrent: true,
                  onMoveOut: _markAsMovedOut,
                  onEviction: _initiateEviction,
                  showConfirmDialog: _showConfirmDialog,
                ),

                // Past Tenants
                _TenantList(
                  stream: FirebaseFirestore.instance
                      .collection('bookings')
                      .where('landlordId', isEqualTo: landlordId)
                      .where('tenantStatus', isEqualTo: 'Moved Out')
                      .snapshots(),
                  searchQuery: _searchQuery,
                  isCurrent: false,
                  onMoveOut: _markAsMovedOut,
                  onEviction: _initiateEviction,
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
// Tenant List
// =====================
class _TenantList extends StatelessWidget {
  final Stream<QuerySnapshot> stream;
  final String searchQuery;
  final bool isCurrent;
  final Function(String, String) onMoveOut;
  final Function(String) onEviction;
  final Function({
    required String title,
    required String message,
    required Color confirmColor,
    required String confirmText,
    required VoidCallback onConfirm,
  })
  showConfirmDialog;

  const _TenantList({
    required this.stream,
    required this.searchQuery,
    required this.isCurrent,
    required this.onMoveOut,
    required this.onEviction,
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
                  Icons.people_outline,
                  size: 80,
                  color: Colors.grey.shade300,
                ),
                const SizedBox(height: 16),
                Text(
                  isCurrent ? 'No current tenants' : 'No past tenants',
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

        // Filter by search
        final docs = snapshot.data!.docs.where((doc) {
          final data = doc.data() as Map<String, dynamic>;
          final name = (data['tenantName'] ?? '').toString().toLowerCase();
          final property = (data['propertyTitle'] ?? '')
              .toString()
              .toLowerCase();
          return name.contains(searchQuery) || property.contains(searchQuery);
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
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final doc = docs[index];
            final data = doc.data() as Map<String, dynamic>;

            return _TenantCard(
              docId: doc.id,
              data: data,
              isCurrent: isCurrent,
              onMoveOut: onMoveOut,
              onEviction: onEviction,
              showConfirmDialog: showConfirmDialog,
            );
          },
        );
      },
    );
  }
}

// =====================
// Tenant Card
// =====================
class _TenantCard extends StatelessWidget {
  final String docId;
  final Map<String, dynamic> data;
  final bool isCurrent;
  final Function(String, String) onMoveOut;
  final Function(String) onEviction;
  final Function({
    required String title,
    required String message,
    required Color confirmColor,
    required String confirmText,
    required VoidCallback onConfirm,
  })
  showConfirmDialog;

  const _TenantCard({
    required this.docId,
    required this.data,
    required this.isCurrent,
    required this.onMoveOut,
    required this.onEviction,
    required this.showConfirmDialog,
  });

  @override
  Widget build(BuildContext context) {
    final tenantName = data['tenantName'] ?? 'Unknown Tenant';
    final tenantImage = data['tenantImage'] ?? '';
    final tenantEmail = data['tenantEmail'] ?? '';
    final tenantPhone = data['tenantPhone'] ?? '';
    final propertyTitle = data['propertyTitle'] ?? 'Unknown Property';
    final propertyId = data['propertyId'] ?? '';
    final moveInDate = data['moveInDate'] ?? 'Not specified';
    final moveOutDate = data['moveOutDate'] != null
        ? (data['moveOutDate'] as Timestamp).toDate()
        : null;
    final amount = data['amount'] ?? '0';
    final tenantStatus = data['tenantStatus'] ?? 'Active';
    final isVerified = data['isVerified'] ?? false;

    Color statusColor = tenantStatus == 'Active'
        ? Colors.green
        : tenantStatus == 'Eviction Initiated'
        ? Colors.red
        : Colors.grey;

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
          // ---- Header ----
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.deepPurple.shade50,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(16),
              ),
            ),
            child: Row(
              children: [
                // Avatar
                Stack(
                  children: [
                    CircleAvatar(
                      radius: 30,
                      backgroundColor: Colors.deepPurple.shade100,
                      backgroundImage: tenantImage.isNotEmpty
                          ? NetworkImage(tenantImage)
                          : null,
                      child: tenantImage.isEmpty
                          ? const Icon(
                              Icons.person,
                              color: Colors.deepPurple,
                              size: 30,
                            )
                          : null,
                    ),
                    if (isVerified)
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.verified,
                            color: Colors.blue,
                            size: 14,
                          ),
                        ),
                      ),
                  ],
                ),

                const SizedBox(width: 12),

                // Name and Status
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            tenantName,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (isVerified) ...[
                            const SizedBox(width: 4),
                            const Icon(
                              Icons.verified,
                              color: Colors.blue,
                              size: 14,
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: statusColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: statusColor),
                        ),
                        child: Text(
                          tenantStatus,
                          style: TextStyle(
                            fontSize: 11,
                            color: statusColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // ---- Details ----
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                // Property
                _DetailRow(
                  icon: Icons.home_outlined,
                  label: 'Property',
                  value: propertyTitle,
                ),

                const SizedBox(height: 8),

                // Email
                _DetailRow(
                  icon: Icons.email_outlined,
                  label: 'Email',
                  value: tenantEmail,
                ),

                const SizedBox(height: 8),

                // Phone
                _DetailRow(
                  icon: Icons.phone_outlined,
                  label: 'Phone',
                  value: tenantPhone,
                ),

                const SizedBox(height: 8),

                // Move In Date
                _DetailRow(
                  icon: Icons.calendar_today_outlined,
                  label: 'Move In',
                  value: moveInDate,
                ),

                // Move Out Date (for past tenants)
                if (moveOutDate != null) ...[
                  const SizedBox(height: 8),
                  _DetailRow(
                    icon: Icons.calendar_month_outlined,
                    label: 'Move Out',
                    value:
                        '${moveOutDate.day}/${moveOutDate.month}/${moveOutDate.year}',
                  ),
                ],

                const SizedBox(height: 8),

                // Rent
                _DetailRow(
                  icon: Icons.account_balance_wallet_outlined,
                  label: 'Monthly Rent',
                  value: 'Rs. $amount',
                ),

                // ---- Action Buttons (Current Tenants only) ----
                if (isCurrent) ...[
                  const SizedBox(height: 14),
                  const Divider(height: 1),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      // Message Button
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            // Navigate to messages
                          },
                          icon: const Icon(Icons.chat_outlined, size: 16),
                          label: const Text('Message'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.deepPurple,
                            side: const BorderSide(color: Colors.deepPurple),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(width: 8),

                      // Move Out Button
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            showConfirmDialog(
                              title: 'Mark as Moved Out',
                              message:
                                  'Are you sure? The property will be set back to Available.',
                              confirmColor: Colors.orange,
                              confirmText: 'Confirm',
                              onConfirm: () => onMoveOut(docId, propertyId),
                            );
                          },
                          icon: const Icon(Icons.logout_outlined, size: 16),
                          label: const Text('Move Out'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.orange,
                            side: const BorderSide(color: Colors.orange),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(width: 8),

                      // Eviction Button
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            showConfirmDialog(
                              title: 'Initiate Eviction',
                              message:
                                  'Are you sure you want to initiate eviction? Admin will be notified.',
                              confirmColor: Colors.red,
                              confirmText: 'Initiate',
                              onConfirm: () => onEviction(docId),
                            );
                          },
                          icon: const Icon(Icons.gavel_outlined, size: 16),
                          label: const Text('Evict'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.red,
                            side: const BorderSide(color: Colors.red),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ),
                    ],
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
// Detail Row
// =====================
class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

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
