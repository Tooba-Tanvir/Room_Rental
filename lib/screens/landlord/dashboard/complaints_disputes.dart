//complaints disputes
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class ComplaintsDisputesScreen extends StatefulWidget {
  const ComplaintsDisputesScreen({Key? key}) : super(key: key);

  @override
  State<ComplaintsDisputesScreen> createState() =>
      _ComplaintsDisputesScreenState();
}

class _ComplaintsDisputesScreenState extends State<ComplaintsDisputesScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final String landlordId = FirebaseAuth.instance.currentUser!.uid;
  final TextEditingController _complainController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _complainController.dispose();
    super.dispose();
  }

  // ---- Submit New Complaint ----
  void _submitComplaint(
    String title,
    String description,
    String category,
  ) async {
    await FirebaseFirestore.instance.collection('complaints').add({
      'landlordId': landlordId,
      'title': title,
      'description': description,
      'category': category,
      'status': 'Open',
      'filedBy': 'landlord',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Complaint submitted successfully'),
        backgroundColor: Colors.green,
      ),
    );
  }

  // ---- Show Submit Complaint Dialog ----
  void _showSubmitComplaintDialog() {
    final TextEditingController titleController = TextEditingController();
    final TextEditingController descController = TextEditingController();
    String selectedCategory = 'Tenant Issue';

    final List<String> categories = [
      'Tenant Issue',
      'Payment Dispute',
      'Property Damage',
      'Noise Complaint',
      'Other',
    ];

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text('File a Complaint'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Category Dropdown
                const Text(
                  'Category',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey,
                  ),
                ),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  value: selectedCategory,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: Colors.grey.shade100,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  items: categories.map((cat) {
                    return DropdownMenuItem(
                      value: cat,
                      child: Text(cat, style: const TextStyle(fontSize: 14)),
                    );
                  }).toList(),
                  onChanged: (val) {
                    setDialogState(() => selectedCategory = val!);
                  },
                ),

                const SizedBox(height: 14),

                // Title
                const Text(
                  'Title',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: titleController,
                  decoration: InputDecoration(
                    hintText: 'Brief title of the issue',
                    filled: true,
                    fillColor: Colors.grey.shade100,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),

                const SizedBox(height: 14),

                // Description
                const Text(
                  'Description',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: descController,
                  maxLines: 4,
                  decoration: InputDecoration(
                    hintText: 'Describe the issue in detail...',
                    filled: true,
                    fillColor: Colors.grey.shade100,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                final title = titleController.text.trim();
                final desc = descController.text.trim();
                if (title.isNotEmpty && desc.isNotEmpty) {
                  Navigator.pop(context);
                  _submitComplaint(title, desc, selectedCategory);
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.deepPurple,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const Text('Submit'),
            ),
          ],
        ),
      ),
    );
  }

  // ---- Get Status Color ----
  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'open':
        return Colors.orange;
      case 'under review':
        return Colors.blue;
      case 'resolved':
        return Colors.green;
      case 'closed':
        return Colors.grey;
      case 'rejected':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  // ---- Get Status Icon ----
  IconData _getStatusIcon(String status) {
    switch (status.toLowerCase()) {
      case 'open':
        return Icons.pending_outlined;
      case 'under review':
        return Icons.manage_search_outlined;
      case 'resolved':
        return Icons.check_circle_outline;
      case 'closed':
        return Icons.cancel_outlined;
      case 'rejected':
        return Icons.do_not_disturb_outlined;
      default:
        return Icons.help_outline;
    }
  }

  // ---- Get Category Icon ----
  IconData _getCategoryIcon(String category) {
    switch (category.toLowerCase()) {
      case 'tenant issue':
        return Icons.person_outline;
      case 'payment dispute':
        return Icons.account_balance_wallet_outlined;
      case 'property damage':
        return Icons.home_repair_service_outlined;
      case 'noise complaint':
        return Icons.volume_off_outlined;
      default:
        return Icons.report_problem_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: const Text(
          'Complaints & Disputes',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            onPressed: _showSubmitComplaintDialog,
            icon: const Icon(Icons.add_circle_outline),
            tooltip: 'File a Complaint',
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          tabs: [
            _TabWithBadge(
              label: 'Open',
              stream: FirebaseFirestore.instance
                  .collection('complaints')
                  .where('landlordId', isEqualTo: landlordId)
                  .where('status', isEqualTo: 'Open')
                  .snapshots(),
              badgeColor: Colors.orange,
            ),
            const Tab(text: 'Under Review'),
            const Tab(text: 'Resolved'),
          ],
        ),
      ),

      // ---- File Complaint FAB ----
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showSubmitComplaintDialog,
        backgroundColor: Colors.deepPurple,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text(
          'File Complaint',
          style: TextStyle(color: Colors.white),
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
                  label: 'Open',
                  color: Colors.orange,
                  stream: FirebaseFirestore.instance
                      .collection('complaints')
                      .where('landlordId', isEqualTo: landlordId)
                      .where('status', isEqualTo: 'Open')
                      .snapshots(),
                ),
                const SizedBox(width: 8),
                _SummaryTile(
                  label: 'Under Review',
                  color: Colors.blue,
                  stream: FirebaseFirestore.instance
                      .collection('complaints')
                      .where('landlordId', isEqualTo: landlordId)
                      .where('status', isEqualTo: 'Under Review')
                      .snapshots(),
                ),
                const SizedBox(width: 8),
                _SummaryTile(
                  label: 'Resolved',
                  color: Colors.green,
                  stream: FirebaseFirestore.instance
                      .collection('complaints')
                      .where('landlordId', isEqualTo: landlordId)
                      .where('status', isEqualTo: 'Resolved')
                      .snapshots(),
                ),
              ],
            ),
          ),

          // ---- Tab Views ----
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                // Open
                _ComplaintsList(
                  stream: FirebaseFirestore.instance
                      .collection('complaints')
                      .where('landlordId', isEqualTo: landlordId)
                      .where('status', isEqualTo: 'Open')
                      .orderBy('createdAt', descending: true)
                      .snapshots(),
                  getStatusColor: _getStatusColor,
                  getStatusIcon: _getStatusIcon,
                  getCategoryIcon: _getCategoryIcon,
                  emptyMessage: 'No open complaints',
                  emptyIcon: Icons.check_circle_outline,
                ),

                // Under Review
                _ComplaintsList(
                  stream: FirebaseFirestore.instance
                      .collection('complaints')
                      .where('landlordId', isEqualTo: landlordId)
                      .where('status', isEqualTo: 'Under Review')
                      .orderBy('createdAt', descending: true)
                      .snapshots(),
                  getStatusColor: _getStatusColor,
                  getStatusIcon: _getStatusIcon,
                  getCategoryIcon: _getCategoryIcon,
                  emptyMessage: 'No complaints under review',
                  emptyIcon: Icons.manage_search_outlined,
                ),

                // Resolved
                _ComplaintsList(
                  stream: FirebaseFirestore.instance
                      .collection('complaints')
                      .where('landlordId', isEqualTo: landlordId)
                      .where('status', isEqualTo: 'Resolved')
                      .orderBy('createdAt', descending: true)
                      .snapshots(),
                  getStatusColor: _getStatusColor,
                  getStatusIcon: _getStatusIcon,
                  getCategoryIcon: _getCategoryIcon,
                  emptyMessage: 'No resolved complaints yet',
                  emptyIcon: Icons.history_outlined,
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
                    style: const TextStyle(
                      fontSize: 10,
                      color: Colors.white,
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
// Complaints List
// =====================
class _ComplaintsList extends StatelessWidget {
  final Stream<QuerySnapshot> stream;
  final Color Function(String) getStatusColor;
  final IconData Function(String) getStatusIcon;
  final IconData Function(String) getCategoryIcon;
  final String emptyMessage;
  final IconData emptyIcon;

  const _ComplaintsList({
    required this.stream,
    required this.getStatusColor,
    required this.getStatusIcon,
    required this.getCategoryIcon,
    required this.emptyMessage,
    required this.emptyIcon,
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
                Icon(emptyIcon, size: 80, color: Colors.grey.shade300),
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

        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
          itemCount: snapshot.data!.docs.length,
          itemBuilder: (context, index) {
            final doc = snapshot.data!.docs[index];
            final data = doc.data() as Map<String, dynamic>;

            return _ComplaintCard(
              complaintId: doc.id,
              data: data,
              getStatusColor: getStatusColor,
              getStatusIcon: getStatusIcon,
              getCategoryIcon: getCategoryIcon,
            );
          },
        );
      },
    );
  }
}

// =====================
// Complaint Card
// =====================
class _ComplaintCard extends StatelessWidget {
  final String complaintId;
  final Map<String, dynamic> data;
  final Color Function(String) getStatusColor;
  final IconData Function(String) getStatusIcon;
  final IconData Function(String) getCategoryIcon;

  const _ComplaintCard({
    required this.complaintId,
    required this.data,
    required this.getStatusColor,
    required this.getStatusIcon,
    required this.getCategoryIcon,
  });

  @override
  Widget build(BuildContext context) {
    final title = data['title'] ?? 'No Title';
    final description = data['description'] ?? '';
    final category = data['category'] ?? 'Other';
    final status = data['status'] ?? 'Open';
    final adminNote = data['adminNote'];
    final filedBy = data['filedBy'] ?? 'landlord';
    final createdAt = data['createdAt'] != null
        ? (data['createdAt'] as Timestamp).toDate()
        : DateTime.now();
    final updatedAt = data['updatedAt'] != null
        ? (data['updatedAt'] as Timestamp).toDate()
        : DateTime.now();

    final statusColor = getStatusColor(status);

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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ---- Color Top Bar ----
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
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ---- Header ----
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Category Icon
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: statusColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        getCategoryIcon(category),
                        color: statusColor,
                        size: 22,
                      ),
                    ),

                    const SizedBox(width: 12),

                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade100,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  category,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              if (filedBy == 'tenant')
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.red.shade50,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    'Filed by Tenant',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.red.shade700,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // Status Badge
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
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
                            getStatusIcon(status),
                            size: 12,
                            color: statusColor,
                          ),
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

                // ---- Description ----
                Text(
                  description,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Colors.black87,
                    height: 1.5,
                  ),
                ),

                const SizedBox(height: 12),

                // ---- Dates ----
                Row(
                  children: [
                    Icon(
                      Icons.calendar_today_outlined,
                      size: 12,
                      color: Colors.grey.shade400,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Filed: ${createdAt.day}/${createdAt.month}/${createdAt.year}',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade400,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Icon(
                      Icons.update_outlined,
                      size: 12,
                      color: Colors.grey.shade400,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Updated: ${updatedAt.day}/${updatedAt.month}/${updatedAt.year}',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade400,
                      ),
                    ),
                  ],
                ),

                // ---- Admin Note ----
                if (adminNote != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.blue.shade100),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.admin_panel_settings,
                              size: 14,
                              color: Colors.blue.shade700,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Admin Note',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: Colors.blue.shade700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          adminNote,
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.blue.shade900,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // ---- Resolved Message ----
                if (status == 'Resolved') ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.green.shade100),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.check_circle,
                          color: Colors.green.shade700,
                          size: 16,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'This complaint has been resolved by admin.',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.green.shade700,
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
