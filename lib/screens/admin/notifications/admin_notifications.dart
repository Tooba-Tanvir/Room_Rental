import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AdminNotificationsScreen extends StatefulWidget {
  const AdminNotificationsScreen({Key? key})
      : super(key: key);

  @override
  State<AdminNotificationsScreen> createState() =>
      _AdminNotificationsScreenState();
}

class _AdminNotificationsScreenState
    extends State<AdminNotificationsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final String adminId =
      FirebaseAuth.instance.currentUser!.uid;

  // ---- Send Notification Controllers ----
  final TextEditingController _titleController =
      TextEditingController();
  final TextEditingController _bodyController =
      TextEditingController();
  String _selectedType = 'system';
  String _selectedTarget = 'All Users';
  String? _selectedUserId;
  String? _selectedUserName;

  final List<String> _notifTypes = [
    'system',
    'booking',
    'payment',
    'complaint',
    'property',
    'tenant',
    'dispute',
  ];

  final List<String> _targetOptions = [
    'All Users',
    'All Tenants',
    'All Landlords',
    'Specific User',
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  // ---- Send Notification ----
  void _sendNotification() async {
    final title = _titleController.text.trim();
    final body = _bodyController.text.trim();

    if (title.isEmpty || body.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Please fill title and message'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_selectedTarget == 'Specific User' &&
        _selectedUserId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a user'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    try {
      if (_selectedTarget == 'All Users') {
        // Send to all users
        final users = await FirebaseFirestore.instance
            .collection('users')
            .get();

        final batch = FirebaseFirestore.instance.batch();
        for (var user in users.docs) {
          final ref = FirebaseFirestore.instance
              .collection('notifications')
              .doc();
          batch.set(ref, {
            'userId': user.id,
            'title': title,
            'body': body,
            'type': _selectedType,
            'isRead': false,
            'sentByAdmin': true,
            'createdAt': FieldValue.serverTimestamp(),
          });
        }
        await batch.commit();

      } else if (_selectedTarget == 'All Tenants') {
        // Send to all tenants
        final tenants = await FirebaseFirestore.instance
            .collection('users')
            .where('role', isEqualTo: 'tenant')
            .get();

        final batch = FirebaseFirestore.instance.batch();
        for (var tenant in tenants.docs) {
          final ref = FirebaseFirestore.instance
              .collection('notifications')
              .doc();
          batch.set(ref, {
            'userId': tenant.id,
            'title': title,
            'body': body,
            'type': _selectedType,
            'isRead': false,
            'sentByAdmin': true,
            'createdAt': FieldValue.serverTimestamp(),
          });
        }
        await batch.commit();

      } else if (_selectedTarget == 'All Landlords') {
        // Send to all landlords
        final landlords = await FirebaseFirestore
            .instance
            .collection('users')
            .where('role', isEqualTo: 'landlord')
            .get();

        final batch = FirebaseFirestore.instance.batch();
        for (var landlord in landlords.docs) {
          final ref = FirebaseFirestore.instance
              .collection('notifications')
              .doc();
          batch.set(ref, {
            'userId': landlord.id,
            'title': title,
            'body': body,
            'type': _selectedType,
            'isRead': false,
            'sentByAdmin': true,
            'createdAt': FieldValue.serverTimestamp(),
          });
        }
        await batch.commit();

      } else if (_selectedTarget == 'Specific User') {
        // Send to specific user
        await FirebaseFirestore.instance
            .collection('notifications')
            .add({
          'userId': _selectedUserId,
          'title': title,
          'body': body,
          'type': _selectedType,
          'isRead': false,
          'sentByAdmin': true,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      // Clear fields
      _titleController.clear();
      _bodyController.clear();
      setState(() {
        _selectedType = 'system';
        _selectedTarget = 'All Users';
        _selectedUserId = null;
        _selectedUserName = null;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text('Notification sent successfully'),
          backgroundColor: Colors.green,
        ),
      );

    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // ---- Show User Picker Dialog ----
  void _showUserPickerDialog() async {
    final TextEditingController searchController =
        TextEditingController();

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) =>
            AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text('Select User'),
          content: SizedBox(
            width: double.maxFinite,
            height: 400,
            child: Column(
              children: [
                TextField(
                  controller: searchController,
                  onChanged: (_) =>
                      setDialogState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Search user...',
                    prefixIcon: const Icon(
                        Icons.search,
                        color: Colors.deepPurple),
                    filled: true,
                    fillColor: Colors.grey.shade100,
                    contentPadding:
                        const EdgeInsets.symmetric(
                            vertical: 0),
                    border: OutlineInputBorder(
                      borderRadius:
                          BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: StreamBuilder<QuerySnapshot>(
                    stream: FirebaseFirestore.instance
                        .collection('users')
                        .snapshots(),
                    builder: (context, snapshot) {
                      if (!snapshot.hasData) {
                        return const Center(
                            child:
                                CircularProgressIndicator());
                      }

                      final users = snapshot.data!.docs
                          .where((doc) {
                        final data = doc.data()
                            as Map<String, dynamic>;
                        final name = (data['name'] ?? '')
                            .toString()
                            .toLowerCase();
                        final email =
                            (data['email'] ?? '')
                                .toString()
                                .toLowerCase();
                        return name.contains(
                                searchController.text
                                    .toLowerCase()) ||
                            email.contains(
                                searchController.text
                                    .toLowerCase());
                      }).toList();

                      return ListView.builder(
                        itemCount: users.length,
                        itemBuilder: (context, index) {
                          final doc = users[index];
                          final data = doc.data()
                              as Map<String, dynamic>;
                          final name =
                              data['name'] ?? 'Unknown';
                          final email =
                              data['email'] ?? '';
                          final image =
                              data['profileImage'] ?? '';
                          final role =
                              data['role'] ?? 'tenant';

                          return ListTile(
                            leading: CircleAvatar(
                              radius: 20,
                              backgroundColor: Colors
                                  .deepPurple.shade100,
                              backgroundImage:
                                  image.isNotEmpty
                                      ? NetworkImage(
                                          image)
                                      : null,
                              child: image.isEmpty
                                  ? const Icon(
                                      Icons.person,
                                      color: Colors
                                          .deepPurple,
                                      size: 20)
                                  : null,
                            ),
                            title: Text(
                              name,
                              style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight:
                                      FontWeight.bold),
                            ),
                            subtitle: Text(
                              email,
                              style: const TextStyle(
                                  fontSize: 12),
                            ),
                            trailing: Container(
                              padding:
                                  const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3),
                              decoration: BoxDecoration(
                                color: role == 'landlord'
                                    ? Colors
                                        .deepPurple.shade50
                                    : Colors.teal.shade50,
                                borderRadius:
                                    BorderRadius.circular(
                                        10),
                              ),
                              child: Text(
                                role,
                                style: TextStyle(
                                  fontSize: 10,
                                  color: role == 'landlord'
                                      ? Colors.deepPurple
                                      : Colors.teal,
                                ),
                              ),
                            ),
                            onTap: () {
                              setState(() {
                                _selectedUserId = doc.id;
                                _selectedUserName = name;
                              });
                              Navigator.pop(context);
                            },
                          );
                        },
                      );
                    },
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
          ],
        ),
      ),
    );
  }

  // ---- Mark All Read ----
  void _markAllRead() async {
    final batch = FirebaseFirestore.instance.batch();
    final unread = await FirebaseFirestore.instance
        .collection('notifications')
        .where('isRead', isEqualTo: false)
        .get();

    for (var doc in unread.docs) {
      batch.update(
          doc.reference, {'isRead': true});
    }
    await batch.commit();

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content:
            Text('All notifications marked as read'),
        backgroundColor: Colors.green,
      ),
    );
  }

  // ---- Delete All Notifications ----
  void _deleteAllNotifications() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: const Text('Clear All'),
        content: const Text(
            'Delete all notifications from the platform?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              final batch =
                  FirebaseFirestore.instance.batch();
              final all = await FirebaseFirestore
                  .instance
                  .collection('notifications')
                  .get();
              for (var doc in all.docs) {
                batch.delete(doc.reference);
              }
              await batch.commit();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                      'All notifications cleared'),
                  backgroundColor: Colors.red,
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text('Delete All'),
          ),
        ],
      ),
    );
  }

  // ---- Get Notif Icon ----
  IconData _getNotifIcon(String type) {
    switch (type.toLowerCase()) {
      case 'booking':
        return Icons.bookmark_added_outlined;
      case 'payment':
        return Icons.account_balance_wallet_outlined;
      case 'message':
        return Icons.chat_outlined;
      case 'review':
        return Icons.star_outline;
      case 'complaint':
        return Icons.report_problem_outlined;
      case 'tenant':
        return Icons.people_outline;
      case 'property':
        return Icons.home_outlined;
      case 'dispute':
        return Icons.gavel_outlined;
      case 'system':
        return Icons.notifications_outlined;
      default:
        return Icons.notifications_outlined;
    }
  }

  // ---- Get Notif Color ----
  Color _getNotifColor(String type) {
    switch (type.toLowerCase()) {
      case 'booking':
        return Colors.deepPurple;
      case 'payment':
        return Colors.green;
      case 'message':
        return Colors.blue;
      case 'review':
        return Colors.amber;
      case 'complaint':
        return Colors.red;
      case 'tenant':
        return Colors.teal;
      case 'property':
        return Colors.indigo;
      case 'dispute':
        return Colors.orange;
      case 'system':
        return Colors.grey;
      default:
        return Colors.grey;
    }
  }

  // ---- Format Time ----
  String _formatTime(DateTime time) {
    final now = DateTime.now();
    final diff = now.difference(time);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60)
      return '${diff.inMinutes}m ago';
    if (diff.inHours < 24)
      return '${diff.inHours}h ago';
    if (diff.inDays == 1) return 'Yesterday';
    if (diff.inDays < 7)
      return '${diff.inDays}d ago';
    return '${time.day}/${time.month}/${time.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: const Text(
          'Notifications',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          TextButton(
            onPressed: _markAllRead,
            child: const Text(
              'Mark all read',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 12,
              ),
            ),
          ),
          IconButton(
            onPressed: _deleteAllNotifications,
            icon: const Icon(
                Icons.delete_sweep_outlined),
            tooltip: 'Clear All',
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          tabs: const [
            Tab(text: 'All Notifications'),
            Tab(text: 'Send Notification'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [

          // =====================
          // Tab 1: All Notifications
          // =====================
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('notifications')
                .orderBy('createdAt', descending: true)
                .snapshots(),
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

              // Empty
              if (!snapshot.hasData ||
                  snapshot.data!.docs.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment:
                        MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.notifications_none_outlined,
                        size: 80,
                        color: Colors.grey.shade300,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'No notifications yet',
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

              final docs = snapshot.data!.docs;

              // Count unread
              final unreadCount = docs
                  .where((doc) =>
                      (doc.data() as Map<String,
                          dynamic>)['isRead'] ==
                      false)
                  .length;

              return Column(
                children: [

                  // Unread count bar
                  if (unreadCount > 0)
                    Container(
                      color: Colors.deepPurple.shade50,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 10),
                      child: Row(
                        children: [
                          Container(
                            padding:
                                const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.deepPurple,
                              borderRadius:
                                  BorderRadius.circular(
                                      20),
                            ),
                            child: Text(
                              '$unreadCount unread',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight:
                                    FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'Total: ${docs.length} notifications',
                            style: TextStyle(
                              fontSize: 12,
                              color:
                                  Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),

                  // Notifications List
                  Expanded(
                    child: ListView.builder(
                      padding: const EdgeInsets.only(
                          bottom: 20),
                      itemCount: docs.length,
                      itemBuilder: (context, index) {
                        final doc = docs[index];
                        final data = doc.data()
                            as Map<String, dynamic>;
                        final isRead =
                            data['isRead'] ?? false;
                        final type =
                            data['type'] ?? 'system';
                        final title =
                            data['title'] ?? '';
                        final body = data['body'] ?? '';
                        final userId =
                            data['userId'] ?? '';
                        final sentByAdmin =
                            data['sentByAdmin'] ?? false;
                        final createdAt =
                            data['createdAt'] != null
                                ? (data['createdAt']
                                        as Timestamp)
                                    .toDate()
                                : DateTime.now();

                        final color =
                            _getNotifColor(type);

                        return Dismissible(
                          key: Key(doc.id),
                          direction:
                              DismissDirection.endToStart,
                          onDismissed: (_) {
                            FirebaseFirestore.instance
                                .collection(
                                    'notifications')
                                .doc(doc.id)
                                .delete();
                          },
                          background: Container(
                            alignment:
                                Alignment.centerRight,
                            padding: const EdgeInsets
                                .only(right: 20),
                            color: Colors.red,
                            child: const Icon(
                              Icons.delete_outline,
                              color: Colors.white,
                              size: 28,
                            ),
                          ),
                          child: GestureDetector(
                            onTap: () {
                              if (!isRead) {
                                FirebaseFirestore.instance
                                    .collection(
                                        'notifications')
                                    .doc(doc.id)
                                    .update(
                                        {'isRead': true});
                              }
                            },
                            child: Container(
                              margin:
                                  const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 4),
                              decoration: BoxDecoration(
                                color: isRead
                                    ? Colors.white
                                    : Colors.deepPurple
                                        .shade50,
                                borderRadius:
                                    BorderRadius.circular(
                                        14),
                                border: isRead
                                    ? null
                                    : Border.all(
                                        color: Colors
                                            .deepPurple
                                            .shade100),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors
                                        .grey.shade200,
                                    blurRadius: 6,
                                    offset: const Offset(
                                        0, 3),
                                  ),
                                ],
                              ),
                              child: Padding(
                                padding:
                                    const EdgeInsets.all(
                                        14),
                                child: Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment
                                          .start,
                                  children: [

                                    // Icon
                                    Container(
                                      padding:
                                          const EdgeInsets
                                              .all(10),
                                      decoration:
                                          BoxDecoration(
                                        color: color
                                            .withOpacity(
                                                0.12),
                                        shape:
                                            BoxShape.circle,
                                      ),
                                      child: Icon(
                                        _getNotifIcon(
                                            type),
                                        color: color,
                                        size: 22,
                                      ),
                                    ),

                                    const SizedBox(
                                        width: 12),

                                    // Content
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment
                                                .start,
                                        children: [

                                          // Title and Time
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment
                                                    .spaceBetween,
                                            children: [
                                              Expanded(
                                                child:
                                                    Text(
                                                  title,
                                                  style:
                                                      TextStyle(
                                                    fontSize:
                                                        14,
                                                    fontWeight: isRead
                                                        ? FontWeight
                                                            .w500
                                                        : FontWeight
                                                            .bold,
                                                  ),
                                                ),
                                              ),
                                              Text(
                                                _formatTime(
                                                    createdAt),
                                                style:
                                                    TextStyle(
                                                  fontSize:
                                                      11,
                                                  color: isRead
                                                      ? Colors
                                                          .grey
                                                          .shade400
                                                      : Colors
                                                          .deepPurple,
                                                  fontWeight: isRead
                                                      ? FontWeight
                                                          .normal
                                                      : FontWeight
                                                          .w600,
                                                ),
                                              ),
                                            ],
                                          ),

                                          const SizedBox(
                                              height: 4),

                                          // Body
                                          Text(
                                            body,
                                            style:
                                                TextStyle(
                                              fontSize: 13,
                                              color: Colors
                                                  .grey
                                                  .shade600,
                                              height: 1.4,
                                            ),
                                          ),

                                          const SizedBox(
                                              height: 8),

                                          // Badges Row
                                          Row(
                                            children: [
                                              Container(
                                                padding: const EdgeInsets
                                                    .symmetric(
                                                    horizontal:
                                                        8,
                                                    vertical:
                                                        3),
                                                decoration:
                                                    BoxDecoration(
                                                  color: color
                                                      .withOpacity(
                                                          0.1),
                                                  borderRadius:
                                                      BorderRadius
                                                          .circular(
                                                              10),
                                                ),
                                                child:
                                                    Text(
                                                  type[0]
                                                          .toUpperCase() +
                                                      type.substring(
                                                          1),
                                                  style:
                                                      TextStyle(
                                                    fontSize:
                                                        11,
                                                    color:
                                                        color,
                                                    fontWeight:
                                                        FontWeight
                                                            .w600,
                                                  ),
                                                ),
                                              ),
                                              if (sentByAdmin) ...[
                                                const SizedBox(
                                                    width:
                                                        6),
                                                Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                      horizontal:
                                                          8,
                                                      vertical:
                                                          3),
                                                  decoration:
                                                      BoxDecoration(
                                                    color: Colors
                                                        .deepPurple
                                                        .shade50,
                                                    borderRadius:
                                                        BorderRadius
                                                            .circular(
                                                                10),
                                                  ),
                                                  child:
                                                      const Text(
                                                    'Admin',
                                                    style:
                                                        TextStyle(
                                                      fontSize:
                                                          11,
                                                      color: Colors
                                                          .deepPurple,
                                                      fontWeight:
                                                          FontWeight
                                                              .w600,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                              const Spacer(),
                                              if (!isRead)
                                                Container(
                                                  width: 8,
                                                  height:
                                                      8,
                                                  decoration:
                                                      const BoxDecoration(
                                                    color: Colors
                                                        .deepPurple,
                                                    shape:
                                                        BoxShape
                                                            .circle,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              );
            },
          ),

          // =====================
          // Tab 2: Send Notification
          // =====================
          SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [

                // ---- Header Card ----
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.deepPurple,
                        Colors.deepPurple.shade300,
                      ],
                    ),
                    borderRadius:
                        BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding:
                            const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white
                              .withOpacity(0.2),
                          borderRadius:
                              BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.send_outlined,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 14),
                      const Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Send Notification',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight:
                                  FontWeight.bold,
                            ),
                          ),
                          Text(
                            'Notify users instantly',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // ---- Form Card ----
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius:
                        BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.grey.shade200,
                        blurRadius: 6,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [

                      // Target
                      _FormLabel(label: 'Send To'),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<String>(
                        value: _selectedTarget,
                        decoration: _inputDecoration(
                          hint: 'Select target',
                          icon: Icons.people_outline,
                        ),
                        items: _targetOptions.map((t) {
                          return DropdownMenuItem(
                            value: t,
                            child: Text(t),
                          );
                        }).toList(),
                        onChanged: (val) => setState(
                            () {
                          _selectedTarget = val!;
                          _selectedUserId = null;
                          _selectedUserName = null;
                        }),
                      ),

                      // User Picker (if Specific User)
                      if (_selectedTarget ==
                          'Specific User') ...[
                        const SizedBox(height: 14),
                        _FormLabel(
                            label: 'Select User'),
                        const SizedBox(height: 6),
                        GestureDetector(
                          onTap: _showUserPickerDialog,
                          child: Container(
                            padding:
                                const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color:
                                  Colors.grey.shade100,
                              borderRadius:
                                  BorderRadius.circular(
                                      10),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.person_search_outlined,
                                  color:
                                      Colors.deepPurple,
                                  size: 20,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    _selectedUserName ??
                                        'Tap to select a user',
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: _selectedUserName !=
                                              null
                                          ? Colors
                                              .black87
                                          : Colors.grey,
                                    ),
                                  ),
                                ),
                                const Icon(
                                  Icons.arrow_drop_down,
                                  color: Colors.grey,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],

                      const SizedBox(height: 14),

                      // Type
                      _FormLabel(
                          label: 'Notification Type'),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<String>(
                        value: _selectedType,
                        decoration: _inputDecoration(
                          hint: 'Select type',
                          icon: Icons
                              .category_outlined,
                        ),
                        items: _notifTypes.map((t) {
                          return DropdownMenuItem(
                            value: t,
                            child: Text(
                              t[0].toUpperCase() +
                                  t.substring(1),
                            ),
                          );
                        }).toList(),
                        onChanged: (val) => setState(
                            () => _selectedType = val!),
                      ),

                      const SizedBox(height: 14),

                      // Title
                      _FormLabel(label: 'Title'),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _titleController,
                        decoration: _inputDecoration(
                          hint:
                              'Enter notification title',
                          icon: Icons.title_outlined,
                        ),
                      ),

                      const SizedBox(height: 14),

                      // Message
                      _FormLabel(label: 'Message'),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _bodyController,
                        maxLines: 4,
                        decoration: _inputDecoration(
                          hint:
                              'Enter notification message...',
                          icon:
                              Icons.message_outlined,
                        ),
                      ),

                      const SizedBox(height: 20),

                      // Send Button
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton.icon(
                          onPressed: _sendNotification,
                          icon: const Icon(
                              Icons.send_outlined),
                          label: Text(
                            _selectedTarget ==
                                    'All Users'
                                ? 'Send to All Users'
                                : _selectedTarget ==
                                        'All Tenants'
                                    ? 'Send to All Tenants'
                                    : _selectedTarget ==
                                            'All Landlords'
                                        ? 'Send to All Landlords'
                                        : 'Send to $_selectedUserName',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight:
                                  FontWeight.bold,
                            ),
                          ),
                          style:
                              ElevatedButton.styleFrom(
                            backgroundColor:
                                Colors.deepPurple,
                            foregroundColor:
                                Colors.white,
                            shape:
                                RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius.circular(
                                      12),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // ---- Recent Sent ----
                const Text(
                  'Recently Sent',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('notifications')
                      .where('sentByAdmin',
                          isEqualTo: true)
                      .orderBy('createdAt',
                          descending: true)
                      .limit(5)
                      .snapshots(),
                  builder: (context, snapshot) {
                    if (!snapshot.hasData ||
                        snapshot.data!.docs.isEmpty) {
                      return Container(
                        padding:
                            const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius:
                              BorderRadius.circular(12),
                        ),
                        child: const Center(
                          child: Text(
                            'No notifications sent yet',
                            style: TextStyle(
                                color: Colors.grey),
                          ),
                        ),
                      );
                    }

                    return Column(
                      children: snapshot.data!.docs
                          .map((doc) {
                        final data = doc.data()
                            as Map<String, dynamic>;
                        final type =
                            data['type'] ?? 'system';
                        final color =
                            _getNotifColor(type);
                        final createdAt =
                            data['createdAt'] != null
                                ? (data['createdAt']
                                        as Timestamp)
                                    .toDate()
                                : DateTime.now();

                        return Container(
                          margin: const EdgeInsets.only(
                              bottom: 10),
                          padding:
                              const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius:
                                BorderRadius.circular(
                                    12),
                            boxShadow: [
                              BoxShadow(
                                color: Colors
                                    .grey.shade200,
                                blurRadius: 6,
                                offset:
                                    const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding:
                                    const EdgeInsets.all(
                                        8),
                                decoration: BoxDecoration(
                                  color: color
                                      .withOpacity(0.1),
                                  shape:
                                      BoxShape.circle,
                                ),
                                child: Icon(
                                  _getNotifIcon(type),
                                  color: color,
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment
                                          .start,
                                  children: [
                                    Text(
                                      data['title'] ??
                                          '',
                                      style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight:
                                              FontWeight
                                                  .bold),
                                      overflow:
                                          TextOverflow
                                              .ellipsis,
                                    ),
                                    Text(
                                      data['body'] ?? '',
                                      style: const TextStyle(
                                          fontSize: 12,
                                          color:
                                              Colors.grey),
                                      overflow:
                                          TextOverflow
                                              .ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                _formatTime(createdAt),
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors
                                      .grey.shade400,
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),

                const SizedBox(height: 30),
              ],
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String hint,
    required IconData icon,
  }) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: Icon(icon, color: Colors.deepPurple),
      filled: true,
      fillColor: Colors.grey.shade100,
      contentPadding: const EdgeInsets.symmetric(
          horizontal: 12, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide.none,
      ),
    );
  }
}

// =====================
// Form Label
// =====================
class _FormLabel extends StatelessWidget {
  final String label;
  const _FormLabel({required this.label});

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: Colors.grey,
      ),
    );
  }
}