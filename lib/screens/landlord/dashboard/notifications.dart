//notifications
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({Key? key}) : super(key: key);

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final String landlordId = FirebaseAuth.instance.currentUser!.uid;

  // ---- Mark Single as Read ----
  void _markAsRead(String notifId) async {
    await FirebaseFirestore.instance
        .collection('notifications')
        .doc(notifId)
        .update({'isRead': true});
  }

  // ---- Mark All as Read ----
  void _markAllAsRead() async {
    final batch = FirebaseFirestore.instance.batch();

    final unread = await FirebaseFirestore.instance
        .collection('notifications')
        .where('userId', isEqualTo: landlordId)
        .where('isRead', isEqualTo: false)
        .get();

    for (var doc in unread.docs) {
      batch.update(doc.reference, {'isRead': true});
    }

    await batch.commit();

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('All notifications marked as read'),
        backgroundColor: Colors.green,
      ),
    );
  }

  // ---- Delete Single Notification ----
  void _deleteNotification(String notifId) async {
    await FirebaseFirestore.instance
        .collection('notifications')
        .doc(notifId)
        .delete();
  }

  // ---- Clear All Notifications ----
  void _clearAllNotifications() async {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Clear All Notifications'),
        content: const Text(
          'Are you sure you want to delete all notifications? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              final batch = FirebaseFirestore.instance.batch();
              final all = await FirebaseFirestore.instance
                  .collection('notifications')
                  .where('userId', isEqualTo: landlordId)
                  .get();
              for (var doc in all.docs) {
                batch.delete(doc.reference);
              }
              await batch.commit();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('All notifications cleared'),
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
            child: const Text('Clear All'),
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
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays == 1) return 'Yesterday';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${time.day}/${time.month}/${time.year}';
  }

  // ---- Group Notifications by Date ----
  Map<String, List<QueryDocumentSnapshot>> _groupByDate(
    List<QueryDocumentSnapshot> docs,
  ) {
    final Map<String, List<QueryDocumentSnapshot>> grouped = {};

    for (var doc in docs) {
      final data = doc.data() as Map<String, dynamic>;
      final createdAt = data['createdAt'] != null
          ? (data['createdAt'] as Timestamp).toDate()
          : DateTime.now();

      final now = DateTime.now();
      final diff = now.difference(createdAt);

      String group;
      if (diff.inDays == 0) {
        group = 'Today';
      } else if (diff.inDays == 1) {
        group = 'Yesterday';
      } else if (diff.inDays < 7) {
        group = 'This Week';
      } else {
        group = 'Older';
      }

      grouped.putIfAbsent(group, () => []).add(doc);
    }

    return grouped;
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
          // Mark all read
          TextButton(
            onPressed: _markAllAsRead,
            child: const Text(
              'Mark all read',
              style: TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ),
          // Clear all
          IconButton(
            onPressed: _clearAllNotifications,
            icon: const Icon(Icons.delete_sweep_outlined),
            tooltip: 'Clear All',
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('notifications')
            .where('userId', isEqualTo: landlordId)
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          // Loading
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: Colors.deepPurple),
            );
          }

          // Error
          if (snapshot.hasError) {
            return const Center(child: Text('No Record Found!'));
          }

          // Empty
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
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
                  const SizedBox(height: 8),
                  Text(
                    'You are all caught up!',
                    style: TextStyle(fontSize: 13, color: Colors.grey.shade400),
                  ),
                ],
              ),
            );
          }

          final grouped = _groupByDate(snapshot.data!.docs);
          final groupOrder = ['Today', 'Yesterday', 'This Week', 'Older'];

          return ListView.builder(
            padding: const EdgeInsets.only(bottom: 20),
            itemCount: groupOrder.where((g) => grouped.containsKey(g)).length,
            itemBuilder: (context, groupIndex) {
              final validGroups = groupOrder
                  .where((g) => grouped.containsKey(g))
                  .toList();
              final groupName = validGroups[groupIndex];
              final groupDocs = grouped[groupName]!;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ---- Group Header ----
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: Text(
                      groupName,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey.shade500,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),

                  // ---- Notifications in Group ----
                  ...groupDocs.map((doc) {
                    final data = doc.data() as Map<String, dynamic>;
                    return _NotificationTile(
                      notifId: doc.id,
                      data: data,
                      getNotifIcon: _getNotifIcon,
                      getNotifColor: _getNotifColor,
                      formatTime: _formatTime,
                      onRead: _markAsRead,
                      onDelete: _deleteNotification,
                    );
                  }).toList(),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

// =====================
// Notification Tile
// =====================
class _NotificationTile extends StatelessWidget {
  final String notifId;
  final Map<String, dynamic> data;
  final IconData Function(String) getNotifIcon;
  final Color Function(String) getNotifColor;
  final String Function(DateTime) formatTime;
  final Function(String) onRead;
  final Function(String) onDelete;

  const _NotificationTile({
    required this.notifId,
    required this.data,
    required this.getNotifIcon,
    required this.getNotifColor,
    required this.formatTime,
    required this.onRead,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final title = data['title'] ?? 'Notification';
    final body = data['body'] ?? '';
    final type = data['type'] ?? 'system';
    final isRead = data['isRead'] ?? false;
    final createdAt = data['createdAt'] != null
        ? (data['createdAt'] as Timestamp).toDate()
        : DateTime.now();

    final color = getNotifColor(type);

    return Dismissible(
      key: Key(notifId),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onDelete(notifId),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: Colors.red,
        child: const Icon(Icons.delete_outline, color: Colors.white, size: 28),
      ),
      child: GestureDetector(
        onTap: () {
          if (!isRead) onRead(notifId);
        },
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          decoration: BoxDecoration(
            color: isRead ? Colors.white : Colors.deepPurple.shade50,
            borderRadius: BorderRadius.circular(14),
            border: isRead
                ? null
                : Border.all(color: Colors.deepPurple.shade100),
            boxShadow: [
              BoxShadow(
                color: Colors.grey.shade200,
                blurRadius: 6,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ---- Icon ----
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(getNotifIcon(type), color: color, size: 22),
                ),

                const SizedBox(width: 12),

                // ---- Content ----
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Title and Time Row
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: isRead
                                    ? FontWeight.w500
                                    : FontWeight.bold,
                                color: Colors.black87,
                              ),
                            ),
                          ),
                          Text(
                            formatTime(createdAt),
                            style: TextStyle(
                              fontSize: 11,
                              color: isRead
                                  ? Colors.grey.shade400
                                  : Colors.deepPurple,
                              fontWeight: isRead
                                  ? FontWeight.normal
                                  : FontWeight.w600,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 4),

                      // Body
                      Text(
                        body,
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey.shade600,
                          height: 1.4,
                        ),
                      ),

                      const SizedBox(height: 8),

                      // Type Badge and Unread Dot
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: color.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              type[0].toUpperCase() + type.substring(1),
                              style: TextStyle(
                                fontSize: 11,
                                color: color,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (!isRead)
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: Colors.deepPurple,
                                shape: BoxShape.circle,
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
  }
}
