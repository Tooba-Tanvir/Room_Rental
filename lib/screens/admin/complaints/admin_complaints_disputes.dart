import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AdminComplaintsDisputesScreen extends StatefulWidget {
  const AdminComplaintsDisputesScreen({Key? key})
      : super(key: key);

  @override
  State<AdminComplaintsDisputesScreen> createState() =>
      _AdminComplaintsDisputesScreenState();
}

class _AdminComplaintsDisputesScreenState
    extends State<AdminComplaintsDisputesScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String _searchQuery = '';
  String _selectedCategory = 'All';

  final List<String> _categories = [
    'All',
    'Tenant Issue',
    'Landlord Issue',
    'Payment Dispute',
    'Property Damage',
    'Noise Complaint',
    'Safety Issue',
    'Maintenance Issue',
    'Other',
  ];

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

  // ---- Update Complaint Status ----
  void _updateStatus(String complaintId,
      String status, String? note) async {
    final Map<String, dynamic> updateData = {
      'status': status,
      'updatedAt': FieldValue.serverTimestamp(),
    };

    if (note != null && note.isNotEmpty) {
      updateData['adminNote'] = note;
    }

    await FirebaseFirestore.instance
        .collection('complaints')
        .doc(complaintId)
        .update(updateData);

    // Send notification to user
    final complaintDoc = await FirebaseFirestore
        .instance
        .collection('complaints')
        .doc(complaintId)
        .get();

    final complaintData =
        complaintDoc.data() as Map<String, dynamic>;
    final userId =
        complaintData['tenantId'] ?? complaintData['landlordId'] ?? '';

    if (userId.isNotEmpty) {
      await FirebaseFirestore.instance
          .collection('notifications')
          .add({
        'userId': userId,
        'title': 'Complaint Status Updated',
        'body':
            'Your complaint "${complaintData['title']}" has been marked as $status',
        'type': 'complaint',
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Complaint marked as $status'),
        backgroundColor: Colors.green,
      ),
    );
  }

  // ---- Show Action Dialog ----
  void _showActionDialog(
      String complaintId, String currentStatus,
      Map<String, dynamic> data) {
    final TextEditingController noteController =
        TextEditingController(
            text: data['adminNote'] ?? '');
    String selectedStatus = currentStatus;

    final List<String> statuses = [
      'Open',
      'Under Review',
      'Resolved',
      'Rejected',
      'Closed',
    ];

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) =>
            AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.deepPurple.shade50,
                  borderRadius:
                      BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.admin_panel_settings,
                  color: Colors.deepPurple,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              const Text('Take Action'),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [

                // Complaint Title
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius:
                        BorderRadius.circular(8),
                  ),
                  child: Text(
                    data['title'] ?? 'No Title',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),

                const SizedBox(height: 14),

                // Status Dropdown
                const Text(
                  'Update Status',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey,
                  ),
                ),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  value: selectedStatus,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: Colors.grey.shade100,
                    contentPadding:
                        const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8),
                    border: OutlineInputBorder(
                      borderRadius:
                          BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  items: statuses.map((status) {
                    return DropdownMenuItem(
                      value: status,
                      child: Text(status),
                    );
                  }).toList(),
                  onChanged: (val) {
                    setDialogState(
                        () => selectedStatus = val!);
                  },
                ),

                const SizedBox(height: 14),

                // Admin Note
                const Text(
                  'Admin Note',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: noteController,
                  maxLines: 3,
                  decoration: InputDecoration(
                    hintText:
                        'Write a note for the user...',
                    filled: true,
                    fillColor: Colors.grey.shade100,
                    contentPadding:
                        const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius:
                          BorderRadius.circular(10),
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
                Navigator.pop(context);
                _updateStatus(
                  complaintId,
                  selectedStatus,
                  noteController.text.trim(),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.deepPurple,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius:
                      BorderRadius.circular(8),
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
      case 'landlord issue':
        return Icons.manage_accounts_outlined;
      case 'payment dispute':
        return Icons.account_balance_wallet_outlined;
      case 'property damage':
        return Icons.home_repair_service_outlined;
      case 'noise complaint':
        return Icons.volume_off_outlined;
      case 'safety issue':
        return Icons.health_and_safety_outlined;
      case 'maintenance issue':
        return Icons.build_outlined;
      default:
        return Icons.report_problem_outlined;
    }
  }

  // ---- Get Stream ----
  Stream<QuerySnapshot> _getStream(String status) {
    if (status == 'All') {
      return FirebaseFirestore.instance
          .collection('complaints')
          .orderBy('createdAt', descending: true)
          .snapshots();
    }
    return FirebaseFirestore.instance
        .collection('complaints')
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
          'Complaints & Disputes',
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
                  .collection('complaints')
                  .snapshots(),
              badgeColor: Colors.white,
            ),
            _TabWithBadge(
              label: 'Open',
              stream: FirebaseFirestore.instance
                  .collection('complaints')
                  .where('status',
                      isEqualTo: 'Open')
                  .snapshots(),
              badgeColor: Colors.orange,
            ),
            _TabWithBadge(
              label: 'Under Review',
              stream: FirebaseFirestore.instance
                  .collection('complaints')
                  .where('status',
                      isEqualTo: 'Under Review')
                  .snapshots(),
              badgeColor: Colors.blue,
            ),
            _TabWithBadge(
              label: 'Resolved',
              stream: FirebaseFirestore.instance
                  .collection('complaints')
                  .where('status',
                      isEqualTo: 'Resolved')
                  .snapshots(),
              badgeColor: Colors.green,
            ),
            _TabWithBadge(
              label: 'Rejected',
              stream: FirebaseFirestore.instance
                  .collection('complaints')
                  .where('status',
                      isEqualTo: 'Rejected')
                  .snapshots(),
              badgeColor: Colors.red,
            ),
          ],
        ),
      ),
      body: Column(
        children: [

          // ---- Summary Bar ----
          Container(
            color: Colors.deepPurple,
            padding: const EdgeInsets.fromLTRB(
                16, 0, 16, 16),
            child: Row(
              children: [
                _SummaryTile(
                  label: 'Open',
                  color: Colors.orange,
                  stream: FirebaseFirestore.instance
                      .collection('complaints')
                      .where('status',
                          isEqualTo: 'Open')
                      .snapshots(),
                ),
                const SizedBox(width: 8),
                _SummaryTile(
                  label: 'Reviewing',
                  color: Colors.blue,
                  stream: FirebaseFirestore.instance
                      .collection('complaints')
                      .where('status',
                          isEqualTo: 'Under Review')
                      .snapshots(),
                ),
                const SizedBox(width: 8),
                _SummaryTile(
                  label: 'Resolved',
                  color: Colors.green,
                  stream: FirebaseFirestore.instance
                      .collection('complaints')
                      .where('status',
                          isEqualTo: 'Resolved')
                      .snapshots(),
                ),
                const SizedBox(width: 8),
                _SummaryTile(
                  label: 'Rejected',
                  color: Colors.red,
                  stream: FirebaseFirestore.instance
                      .collection('complaints')
                      .where('status',
                          isEqualTo: 'Rejected')
                      .snapshots(),
                ),
              ],
            ),
          ),

          // ---- Search and Filter Bar ----
          Container(
            color: Colors.white,
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [

                // Search Bar
                TextField(
                  onChanged: (value) => setState(
                      () => _searchQuery =
                          value.toLowerCase()),
                  decoration: InputDecoration(
                    hintText: 'Search complaints...',
                    prefixIcon: const Icon(
                      Icons.search,
                      color: Colors.deepPurple,
                    ),
                    filled: true,
                    fillColor: Colors.grey.shade100,
                    contentPadding:
                        const EdgeInsets.symmetric(
                            vertical: 0),
                    border: OutlineInputBorder(
                      borderRadius:
                          BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),

                const SizedBox(height: 10),

                // Category Filter
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _categories.map((cat) {
                      final isSelected =
                          _selectedCategory == cat;
                      return GestureDetector(
                        onTap: () => setState(() =>
                            _selectedCategory = cat),
                        child: Container(
                          margin: const EdgeInsets.only(
                              right: 8),
                          padding:
                              const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? Colors.deepPurple
                                : Colors.grey.shade100,
                            borderRadius:
                                BorderRadius.circular(20),
                            border: Border.all(
                              color: isSelected
                                  ? Colors.deepPurple
                                  : Colors.grey.shade300,
                            ),
                          ),
                          child: Text(
                            cat,
                            style: TextStyle(
                              fontSize: 12,
                              color: isSelected
                                  ? Colors.white
                                  : Colors.grey.shade700,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),

          // ---- Tab Views ----
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _ComplaintsList(
                  stream: _getStream('All'),
                  searchQuery: _searchQuery,
                  selectedCategory: _selectedCategory,
                  getStatusColor: _getStatusColor,
                  getStatusIcon: _getStatusIcon,
                  getCategoryIcon: _getCategoryIcon,
                  onAction: _showActionDialog,
                  emptyMessage: 'No complaints found',
                ),
                _ComplaintsList(
                  stream: _getStream('Open'),
                  searchQuery: _searchQuery,
                  selectedCategory: _selectedCategory,
                  getStatusColor: _getStatusColor,
                  getStatusIcon: _getStatusIcon,
                  getCategoryIcon: _getCategoryIcon,
                  onAction: _showActionDialog,
                  emptyMessage: 'No open complaints',
                ),
                _ComplaintsList(
                  stream: _getStream('Under Review'),
                  searchQuery: _searchQuery,
                  selectedCategory: _selectedCategory,
                  getStatusColor: _getStatusColor,
                  getStatusIcon: _getStatusIcon,
                  getCategoryIcon: _getCategoryIcon,
                  onAction: _showActionDialog,
                  emptyMessage:
                      'No complaints under review',
                ),
                _ComplaintsList(
                  stream: _getStream('Resolved'),
                  searchQuery: _searchQuery,
                  selectedCategory: _selectedCategory,
                  getStatusColor: _getStatusColor,
                  getStatusIcon: _getStatusIcon,
                  getCategoryIcon: _getCategoryIcon,
                  onAction: _showActionDialog,
                  emptyMessage:
                      'No resolved complaints',
                ),
                _ComplaintsList(
                  stream: _getStream('Rejected'),
                  searchQuery: _searchQuery,
                  selectedCategory: _selectedCategory,
                  getStatusColor: _getStatusColor,
                  getStatusIcon: _getStatusIcon,
                  getCategoryIcon: _getCategoryIcon,
                  onAction: _showActionDialog,
                  emptyMessage:
                      'No rejected complaints',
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
          final count = snapshot.hasData
              ? snapshot.data!.docs.length
              : 0;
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
                  style: const TextStyle(
                    fontSize: 10,
                    color: Colors.white70,
                  ),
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
        final count = snapshot.hasData
            ? snapshot.data!.docs.length
            : 0;
        return Tab(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label),
              if (count > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: badgeColor,
                    borderRadius:
                        BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(
                      fontSize: 10,
                      color:
                          badgeColor == Colors.white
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
// Complaints List
// =====================
class _ComplaintsList extends StatelessWidget {
  final Stream<QuerySnapshot> stream;
  final String searchQuery;
  final String selectedCategory;
  final Color Function(String) getStatusColor;
  final IconData Function(String) getStatusIcon;
  final IconData Function(String) getCategoryIcon;
  final Function(String, String, Map<String, dynamic>)
      onAction;
  final String emptyMessage;

  const _ComplaintsList({
    required this.stream,
    required this.searchQuery,
    required this.selectedCategory,
    required this.getStatusColor,
    required this.getStatusIcon,
    required this.getCategoryIcon,
    required this.onAction,
    required this.emptyMessage,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: stream,
      builder: (context, snapshot) {

        // Loading
        if (snapshot.connectionState ==
            ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(
              color: Colors.deepPurple,
            ),
          );
        }

        // Error
        if (snapshot.hasError) {
          return const Center(
            child: Text('No Record Found!'),
          );
        }

        // Empty
        if (!snapshot.hasData ||
            snapshot.data!.docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment:
                  MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.report_problem_outlined,
                  size: 80,
                  color: Colors.grey.shade300,
                ),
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

        // Filter by search and category
        final docs = snapshot.data!.docs.where((doc) {
          final data =
              doc.data() as Map<String, dynamic>;
          final title = (data['title'] ?? '')
              .toString()
              .toLowerCase();
          final category = (data['category'] ?? '')
              .toString()
              .toLowerCase();
          final filedBy = (data['filedBy'] ?? '')
              .toString()
              .toLowerCase();
          final status = (data['status'] ?? '')
              .toString()
              .toLowerCase();

          final matchesSearch =
              title.contains(searchQuery) ||
                  category.contains(searchQuery) ||
                  filedBy.contains(searchQuery) ||
                  status.contains(searchQuery);

          final matchesCategory =
              selectedCategory == 'All' ||
                  (data['category'] ?? '') ==
                      selectedCategory;

          return matchesSearch && matchesCategory;
        }).toList();

        if (docs.isEmpty) {
          return Center(
            child: Text(
              searchQuery.isNotEmpty
                  ? 'No results for "$searchQuery"'
                  : 'No $selectedCategory complaints',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey.shade500,
              ),
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(
              16, 16, 16, 100),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final doc = docs[index];
            final data =
                doc.data() as Map<String, dynamic>;

            return _ComplaintCard(
              complaintId: doc.id,
              data: data,
              getStatusColor: getStatusColor,
              getStatusIcon: getStatusIcon,
              getCategoryIcon: getCategoryIcon,
              onAction: onAction,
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
  final Function(String, String, Map<String, dynamic>)
      onAction;

  const _ComplaintCard({
    required this.complaintId,
    required this.data,
    required this.getStatusColor,
    required this.getStatusIcon,
    required this.getCategoryIcon,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final title = data['title'] ?? 'No Title';
    final description = data['description'] ?? '';
    final category = data['category'] ?? 'Other';
    final status = data['status'] ?? 'Open';
    final filedBy = data['filedBy'] ?? 'unknown';
    final adminNote = data['adminNote'];
    final tenantId = data['tenantId'] ?? '';
    final landlordId = data['landlordId'] ?? '';
    final propertyId = data['propertyId'] ?? '';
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
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [

                // ---- Header ----
                Row(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [

                    // Category Icon
                    Container(
                      padding:
                          const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: statusColor
                            .withOpacity(0.1),
                        borderRadius:
                            BorderRadius.circular(10),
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
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight:
                                  FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets
                                    .symmetric(
                                    horizontal: 8,
                                    vertical: 2),
                                decoration:
                                    BoxDecoration(
                                  color: Colors
                                      .grey.shade100,
                                  borderRadius:
                                      BorderRadius
                                          .circular(10),
                                ),
                                child: Text(
                                  category,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors
                                        .grey.shade600,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets
                                    .symmetric(
                                    horizontal: 8,
                                    vertical: 2),
                                decoration:
                                    BoxDecoration(
                                  color: filedBy ==
                                          'tenant'
                                      ? Colors
                                          .blue.shade50
                                      : Colors
                                          .purple.shade50,
                                  borderRadius:
                                      BorderRadius
                                          .circular(10),
                                ),
                                child: Text(
                                  'By ${filedBy[0].toUpperCase()}${filedBy.substring(1)}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: filedBy ==
                                            'tenant'
                                        ? Colors
                                            .blue.shade700
                                        : Colors.purple
                                            .shade700,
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
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: statusColor
                            .withOpacity(0.1),
                        borderRadius:
                            BorderRadius.circular(20),
                        border: Border.all(
                            color: statusColor),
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
                              fontWeight:
                                  FontWeight.bold,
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

                // ---- IDs ----
                if (tenantId.isNotEmpty)
                  _IDRow(
                    icon: Icons.person_outline,
                    label: 'Tenant ID',
                    value: tenantId,
                  ),
                if (landlordId.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  _IDRow(
                    icon: Icons.home_outlined,
                    label: 'Landlord ID',
                    value: landlordId,
                  ),
                ],
                if (propertyId.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  _IDRow(
                    icon: Icons.key_outlined,
                    label: 'Property ID',
                    value: propertyId,
                  ),
                ],

                const SizedBox(height: 10),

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
                      borderRadius:
                          BorderRadius.circular(10),
                      border: Border.all(
                          color: Colors.blue.shade100),
                    ),
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.admin_panel_settings,
                              size: 14,
                              color:
                                  Colors.blue.shade700,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Admin Note',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight:
                                    FontWeight.bold,
                                color:
                                    Colors.blue.shade700,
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

                const SizedBox(height: 12),

                // ---- Action Button ----
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => onAction(
                        complaintId, status, data),
                    icon: const Icon(
                      Icons.admin_panel_settings,
                      size: 16,
                    ),
                    label: const Text('Take Action'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor:
                          Colors.deepPurple,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(8),
                      ),
                    ),
                  ),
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
// ID Row
// =====================
class _IDRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _IDRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 14, color: Colors.deepPurple),
        const SizedBox(width: 6),
        Text(
          '$label: ',
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Colors.grey,
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 12,
              color: Colors.black87,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}