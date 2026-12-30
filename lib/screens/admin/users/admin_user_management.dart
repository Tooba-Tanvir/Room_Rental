// admin_user_management_screen.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'admin_user_detail.dart';

class AdminUserManagementScreen extends StatefulWidget {
  const AdminUserManagementScreen({Key? key}) : super(key: key);

  @override
  State<AdminUserManagementScreen> createState() =>
      _AdminUserManagementScreenState();
}

class _AdminUserManagementScreenState extends State<AdminUserManagementScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // ── Search ──
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  // ── Filters ──
  String _sortBy = 'newest';
  bool _showVerifiedOnly = false;
  bool _showSuspendedOnly = false;

  // ── Stats from Firestore ──
  int _totalUsers = 0;
  int _totalLandlords = 0;
  int _totalTenants = 0;
  int _suspendedUsers = 0;
  int _verifiedUsers = 0;
  bool _isLoadingStats = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadStats();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  // ✅ Load summary stats from Firestore
  Future<void> _loadStats() async {
    setState(() => _isLoadingStats = true);
    try {
      final snap = await FirebaseFirestore.instance.collection('users').get();

      int landlords = 0;
      int tenants = 0;
      int suspended = 0;
      int verified = 0;

      for (var doc in snap.docs) {
        // ✅ Null-safe
        final data = doc.data() as Map<String, dynamic>? ?? {};
        final role = data['role']?.toString() ?? '';
        if (role == 'landlord') landlords++;
        if (role == 'tenant') tenants++;
        if (data['isSuspended'] == true) suspended++;
        if (data['isVerified'] == true) verified++;
      }

      if (mounted) {
        setState(() {
          _totalUsers = snap.docs.length;
          _totalLandlords = landlords;
          _totalTenants = tenants;
          _suspendedUsers = suspended;
          _verifiedUsers = verified;
          _isLoadingStats = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingStats = false);
    }
  }

  // ✅ Build Firestore query per tab + filters
  Query _buildQuery(String roleFilter) {
    Query query = FirebaseFirestore.instance.collection('users');

    if (roleFilter != 'all') {
      query = query.where('role', isEqualTo: roleFilter);
    }

    if (_showVerifiedOnly) {
      query = query.where('isVerified', isEqualTo: true);
    }

    if (_showSuspendedOnly) {
      query = query.where('isSuspended', isEqualTo: true);
    }

    switch (_sortBy) {
      case 'oldest':
        query = query.orderBy('createdAt', descending: false);
        break;
      case 'name_az':
        query = query.orderBy('name', descending: false);
        break;
      case 'name_za':
        query = query.orderBy('name', descending: true);
        break;
      case 'newest':
      default:
        query = query.orderBy('createdAt', descending: true);
    }

    return query;
  }

  // ✅ Quick suspend/activate
  Future<void> _quickToggleSuspend(
    BuildContext context,
    String userId,
    String userName,
    bool isSuspended,
  ) async {
    final action = isSuspended ? 'activate' : 'suspend';
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          isSuspended ? 'Activate Account' : 'Suspend Account',
          style: TextStyle(
            color: isSuspended ? Colors.green : Colors.red,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          isSuspended
              ? 'Restore full access to $userName?'
              : 'Block $userName from the platform?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: isSuspended ? Colors.green : Colors.red,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: Text(
              isSuspended ? 'Activate' : 'Suspend',
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await FirebaseFirestore.instance.collection('users').doc(userId).update({
        'isSuspended': !isSuspended,
        if (!isSuspended) 'suspendedAt': FieldValue.serverTimestamp(),
      });

      await FirebaseFirestore.instance.collection('notifications').add({
        'userId': userId,
        'title': isSuspended ? 'Account Activated' : 'Account Suspended',
        'body': isSuspended
            ? 'Your account has been reactivated.'
            : 'Your account has been suspended. Contact support.',
        'type': isSuspended ? 'account_activated' : 'account_suspended',
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
      });

      _loadStats();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isSuspended
                  ? '$userName account activated.'
                  : '$userName account suspended.',
            ),
            backgroundColor: isSuspended ? Colors.green : Colors.red,
          ),
        );
      }
    }
  }

  // ✅ Quick delete user
  Future<void> _quickDeleteUser(
    BuildContext context,
    String userId,
    String userName,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.red),
            SizedBox(width: 8),
            Text('Delete User', style: TextStyle(color: Colors.red)),
          ],
        ),
        content: Text('Delete $userName? This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await FirebaseFirestore.instance.collection('users').doc(userId).delete();
      _loadStats();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$userName deleted.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // ── Sort bottom sheet ──
  void _showSortSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) {
        final options = [
          {
            'key': 'newest',
            'label': 'Newest Joined',
            'icon': Icons.access_time,
          },
          {'key': 'oldest', 'label': 'Oldest Joined', 'icon': Icons.history},
          {
            'key': 'name_az',
            'label': 'Name: A → Z',
            'icon': Icons.sort_by_alpha,
          },
          {
            'key': 'name_za',
            'label': 'Name: Z → A',
            'icon': Icons.sort_by_alpha,
          },
        ];
        return StatefulBuilder(
          builder: (ctx, setModalState) => Container(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Sort By',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                ...options.map(
                  (opt) => ListTile(
                    leading: Icon(
                      opt['icon'] as IconData,
                      color: _sortBy == opt['key']
                          ? Colors.deepPurple
                          : Colors.grey,
                    ),
                    title: Text(
                      opt['label'] as String,
                      style: TextStyle(
                        fontWeight: _sortBy == opt['key']
                            ? FontWeight.bold
                            : FontWeight.normal,
                        color: _sortBy == opt['key']
                            ? Colors.deepPurple
                            : Colors.black87,
                      ),
                    ),
                    trailing: _sortBy == opt['key']
                        ? const Icon(
                            Icons.check_circle,
                            color: Colors.deepPurple,
                          )
                        : null,
                    onTap: () {
                      setState(() => _sortBy = opt['key'] as String);
                      Navigator.pop(context);
                    },
                  ),
                ),
                const Divider(),
                const Text(
                  'Filter',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                ),
                SwitchListTile(
                  title: const Text(
                    'Verified Users Only',
                    style: TextStyle(fontSize: 13),
                  ),
                  value: _showVerifiedOnly,
                  activeColor: Colors.deepPurple,
                  onChanged: (val) {
                    setState(() => _showVerifiedOnly = val);
                    setModalState(() => _showVerifiedOnly = val);
                  },
                ),
                SwitchListTile(
                  title: const Text(
                    'Suspended Users Only',
                    style: TextStyle(fontSize: 13),
                  ),
                  value: _showSuspendedOnly,
                  activeColor: Colors.red,
                  onChanged: (val) {
                    setState(() => _showSuspendedOnly = val);
                    setModalState(() => _showSuspendedOnly = val);
                  },
                ),
                const SizedBox(height: 10),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: const Text(
          'User Management',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.deepPurple,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
        actions: [
          // Filter/Sort
          Stack(
            children: [
              IconButton(
                onPressed: _showSortSheet,
                icon: const Icon(Icons.tune, color: Colors.white),
                tooltip: 'Filter & Sort',
              ),
              if (_showVerifiedOnly || _showSuspendedOnly)
                Positioned(
                  right: 8,
                  top: 8,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
          // Refresh
          IconButton(
            onPressed: _loadStats,
            icon: const Icon(Icons.refresh, color: Colors.white),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          labelStyle: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 13,
          ),
          tabs: const [
            Tab(text: 'All Users'),
            Tab(text: 'Landlords'),
            Tab(text: 'Tenants'),
          ],
        ),
      ),
      body: Column(
        children: [
          // ══════════════════════════════
          //  STATS BANNER
          // ══════════════════════════════
          _isLoadingStats
              ? Container(
                  height: 80,
                  color: Colors.deepPurple,
                  child: const Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  ),
                )
              : Container(
                  color: Colors.deepPurple,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  child: Row(
                    children: [
                      _StatBadge(
                        label: 'Total',
                        value: '$_totalUsers',
                        bgColor: Colors.white24,
                      ),
                      const SizedBox(width: 8),
                      _StatBadge(
                        label: 'Landlords',
                        value: '$_totalLandlords',
                        bgColor: Colors.indigo.withOpacity(0.4),
                      ),
                      const SizedBox(width: 8),
                      _StatBadge(
                        label: 'Tenants',
                        value: '$_totalTenants',
                        bgColor: Colors.teal.withOpacity(0.4),
                      ),
                      const SizedBox(width: 8),
                      _StatBadge(
                        label: 'Suspended',
                        value: '$_suspendedUsers',
                        bgColor: Colors.red.withOpacity(0.3),
                      ),
                      const SizedBox(width: 8),
                      _StatBadge(
                        label: 'Verified',
                        value: '$_verifiedUsers',
                        bgColor: Colors.green.withOpacity(0.3),
                      ),
                    ],
                  ),
                ),

          // ══════════════════════════════
          //  SEARCH BAR
          // ══════════════════════════════
          Container(
            color: Colors.white,
            padding: const EdgeInsets.all(12),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(12),
              ),
              child: TextField(
                controller: _searchController,
                onChanged: (val) =>
                    setState(() => _searchQuery = val.toLowerCase()),
                decoration: InputDecoration(
                  hintText: 'Search by name, email, phone...',
                  hintStyle: const TextStyle(fontSize: 13, color: Colors.grey),
                  prefixIcon: const Icon(
                    Icons.search,
                    color: Colors.deepPurple,
                  ),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(
                            Icons.clear,
                            color: Colors.grey,
                            size: 18,
                          ),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                        )
                      : null,
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ),

          // Active filter chips
          if (_showVerifiedOnly || _showSuspendedOnly)
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
              child: Row(
                children: [
                  const Text(
                    'Active filters:',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                  const SizedBox(width: 8),
                  if (_showVerifiedOnly)
                    _ActiveFilterChip(
                      label: 'Verified Only',
                      color: Colors.green,
                      onRemove: () => setState(() => _showVerifiedOnly = false),
                    ),
                  if (_showSuspendedOnly) ...[
                    const SizedBox(width: 6),
                    _ActiveFilterChip(
                      label: 'Suspended Only',
                      color: Colors.red,
                      onRemove: () =>
                          setState(() => _showSuspendedOnly = false),
                    ),
                  ],
                ],
              ),
            ),

          // ══════════════════════════════
          //  USER LISTS
          // ══════════════════════════════
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _UserList(
                  query: _buildQuery('all'),
                  searchQuery: _searchQuery,
                  onSuspend: (id, name, suspended) =>
                      _quickToggleSuspend(context, id, name, suspended),
                  onDelete: (id, name) => _quickDeleteUser(context, id, name),
                ),
                _UserList(
                  query: _buildQuery('landlord'),
                  searchQuery: _searchQuery,
                  onSuspend: (id, name, suspended) =>
                      _quickToggleSuspend(context, id, name, suspended),
                  onDelete: (id, name) => _quickDeleteUser(context, id, name),
                ),
                _UserList(
                  query: _buildQuery('tenant'),
                  searchQuery: _searchQuery,
                  onSuspend: (id, name, suspended) =>
                      _quickToggleSuspend(context, id, name, suspended),
                  onDelete: (id, name) => _quickDeleteUser(context, id, name),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════
//  USER LIST
// ══════════════════════════════════════════
class _UserList extends StatelessWidget {
  final Query query;
  final String searchQuery;
  final void Function(String id, String name, bool isSuspended) onSuspend;
  final void Function(String id, String name) onDelete;

  const _UserList({
    required this.query,
    required this.searchQuery,
    required this.onSuspend,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: query.snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: Colors.deepPurple),
          );
        }

        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, color: Colors.red, size: 48),
                const SizedBox(height: 12),
                Text(
                  '${snapshot.error}',
                  style: const TextStyle(color: Colors.grey),
                ),
              ],
            ),
          );
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return _buildEmpty('No users found.');
        }

        // Apply local search
        final docs = snapshot.data!.docs.where((doc) {
          if (searchQuery.isEmpty) return true;
          // ✅ Null-safe
          final data = doc.data() as Map<String, dynamic>? ?? {};
          final name = (data['name'] ?? '').toString().toLowerCase();
          final email = (data['email'] ?? '').toString().toLowerCase();
          final phone = (data['phone'] ?? '').toString().toLowerCase();
          return name.contains(searchQuery) ||
              email.contains(searchQuery) ||
              phone.contains(searchQuery);
        }).toList();

        if (docs.isEmpty) {
          return _buildEmpty('No users match your search.');
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            // ✅ Null-safe
            final data = docs[index].data() as Map<String, dynamic>? ?? {};
            final userId = docs[index].id;
            return _UserCard(
              data: data,
              userId: userId,
              onSuspend: () => onSuspend(
                userId,
                data['name'] ?? 'User',
                data['isSuspended'] as bool? ?? false,
              ),
              onDelete: () => onDelete(userId, data['name'] ?? 'User'),
            );
          },
        );
      },
    );
  }

  Widget _buildEmpty(String message) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.people_outline, size: 70, color: Colors.grey.shade300),
          const SizedBox(height: 16),
          Text(
            message,
            style: const TextStyle(
              color: Colors.grey,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════
//  USER CARD
// ══════════════════════════════════════════
class _UserCard extends StatelessWidget {
  final Map<String, dynamic> data;
  final String userId;
  final VoidCallback onSuspend;
  final VoidCallback onDelete;

  const _UserCard({
    required this.data,
    required this.userId,
    required this.onSuspend,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final name = data['name'] ?? 'User';
    final email = data['email'] ?? '';
    final phone = data['phone'] ?? '';
    final role = data['role'] ?? 'tenant';
    final image = data['profileImage'] ?? '';
    final isVerified = data['isVerified'] as bool? ?? false;
    final isSuspended = data['isSuspended'] as bool? ?? false;
    final verificationStatus = data['verificationStatus'] ?? 'not_submitted';

    final createdAt = data['createdAt'];
    String joinDate = '';
    if (createdAt is Timestamp) {
      final dt = createdAt.toDate();
      joinDate = '${dt.day}/${dt.month}/${dt.year}';
    }

    final isLandlord = role == 'landlord';

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => AdminUserDetailScreen(userId: userId),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: isSuspended ? Colors.red.shade50 : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSuspended ? Colors.red.shade200 : Colors.grey.shade200,
            width: isSuspended ? 1.5 : 1,
          ),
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
              // ── Avatar ──
              Stack(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: isLandlord
                        ? Colors.indigo.shade100
                        : Colors.teal.shade100,
                    backgroundImage: image.isNotEmpty
                        ? NetworkImage(image)
                        : null,
                    child: image.isEmpty
                        ? Icon(
                            isLandlord
                                ? Icons.home_work_outlined
                                : Icons.person_outline,
                            color: isLandlord ? Colors.indigo : Colors.teal,
                            size: 24,
                          )
                        : null,
                  ),
                  // Status overlay
                  if (isSuspended)
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: const BoxDecoration(
                          color: Colors.red,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.block,
                          color: Colors.white,
                          size: 12,
                        ),
                      ),
                    )
                  else if (isVerified)
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: const BoxDecoration(
                          color: Colors.green,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.verified,
                          color: Colors.white,
                          size: 12,
                        ),
                      ),
                    ),
                ],
              ),

              const SizedBox(width: 12),

              // ── Info ──
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Name + role badge
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            name,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              color: Colors.black87,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        _RoleBadge(role: role, isLandlord: isLandlord),
                      ],
                    ),
                    const SizedBox(height: 3),

                    // Email
                    if (email.isNotEmpty)
                      Row(
                        children: [
                          const Icon(
                            Icons.email_outlined,
                            size: 12,
                            color: Colors.grey,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              email,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.grey,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),

                    // Phone
                    if (phone.isNotEmpty)
                      Row(
                        children: [
                          const Icon(
                            Icons.phone_outlined,
                            size: 12,
                            color: Colors.grey,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            phone,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),

                    const SizedBox(height: 6),

                    // Status badges row
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        // Verification
                        _VerificationBadge(
                          status: verificationStatus,
                          isVerified: isVerified,
                        ),
                        // Suspended
                        if (isSuspended)
                          _SmallBadge(
                            label: 'Suspended',
                            color: Colors.red,
                            icon: Icons.block,
                          ),
                        // Join date
                        if (joinDate.isNotEmpty)
                          _SmallBadge(
                            label: 'Joined $joinDate',
                            color: Colors.grey,
                            icon: Icons.calendar_today_outlined,
                          ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 8),

              // ── Quick Actions ──
              Column(
                children: [
                  // View detail
                  _QuickAction(
                    icon: Icons.arrow_forward_ios,
                    color: Colors.deepPurple,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => AdminUserDetailScreen(userId: userId),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  // Suspend toggle
                  _QuickAction(
                    icon: isSuspended
                        ? Icons.check_circle_outline
                        : Icons.block_outlined,
                    color: isSuspended ? Colors.green : Colors.orange,
                    onTap: onSuspend,
                  ),
                  const SizedBox(height: 6),
                  // Delete
                  _QuickAction(
                    icon: Icons.delete_outline,
                    color: Colors.red,
                    onTap: onDelete,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════
//  REUSABLE WIDGETS
// ══════════════════════════════════════════

class _StatBadge extends StatelessWidget {
  final String label, value;
  final Color bgColor;

  const _StatBadge({
    required this.label,
    required this.value,
    required this.bgColor,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white.withOpacity(0.8),
                fontSize: 9,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoleBadge extends StatelessWidget {
  final String role;
  final bool isLandlord;
  const _RoleBadge({required this.role, required this.isLandlord});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isLandlord ? Colors.indigo.shade50 : Colors.teal.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isLandlord ? Colors.indigo : Colors.teal,
          width: 0.8,
        ),
      ),
      child: Text(
        isLandlord ? 'Landlord' : 'Tenant',
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: isLandlord ? Colors.indigo : Colors.teal,
        ),
      ),
    );
  }
}

class _VerificationBadge extends StatelessWidget {
  final String status;
  final bool isVerified;
  const _VerificationBadge({required this.status, required this.isVerified});

  @override
  Widget build(BuildContext context) {
    Color color;
    IconData icon;
    String label;

    switch (status) {
      case 'verified':
        color = Colors.green;
        icon = Icons.verified;
        label = 'Verified';
        break;
      case 'pending':
        color = Colors.orange;
        icon = Icons.hourglass_bottom;
        label = 'Pending';
        break;
      case 'rejected':
        color = Colors.red;
        icon = Icons.cancel;
        label = 'Rejected';
        break;
      case 'docs_requested':
        color = Colors.blue;
        icon = Icons.file_present_outlined;
        label = 'Docs Requested';
        break;
      default:
        color = Colors.grey;
        icon = Icons.help_outline;
        label = 'Unverified';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 11),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _SmallBadge extends StatelessWidget {
  final String label;
  final Color color;
  final IconData icon;
  const _SmallBadge({
    required this.label,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 10),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _QuickAction({
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: color, size: 16),
      ),
    );
  }
}

class _ActiveFilterChip extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback onRemove;
  const _ActiveFilterChip({
    required this.label,
    required this.color,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 4),
          GestureDetector(
            onTap: onRemove,
            child: Icon(Icons.close, size: 13, color: color),
          ),
        ],
      ),
    );
  }
}
