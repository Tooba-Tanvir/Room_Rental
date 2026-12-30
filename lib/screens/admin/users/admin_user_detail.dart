// admin_user_detail_screen.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AdminUserDetailScreen extends StatefulWidget {
  final String userId;

  const AdminUserDetailScreen({
    Key? key,
    required this.userId,
  }) : super(key: key);

  @override
  State<AdminUserDetailScreen> createState() =>
      _AdminUserDetailScreenState();
}

class _AdminUserDetailScreenState
    extends State<AdminUserDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // ── User data from Firestore ──
  Map<String, dynamic> _userData = {};
  bool _isLoading = true;
  bool _isUpdating = false;

  // ── Activity stats ──
  int _totalBookings = 0;
  int _activeBookings = 0;
  int _totalProperties = 0; // landlord only
  int _totalReviews = 0;
  int _totalPayments = 0;
  int _totalRevenue = 0;
  int _totalComplaints = 0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _loadUserData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // ✅ Load all user data + activity from Firestore
  Future<void> _loadUserData() async {
    setState(() => _isLoading = true);
    try {
      // 1. Fetch user document
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.userId)
          .get();

      if (!userDoc.exists) {
        if (mounted) setState(() => _isLoading = false);
        return;
      }

      // ✅ Null-safe
      final userData =
          userDoc.data() as Map<String, dynamic>? ?? {};
      final role = userData['role'] ?? 'tenant';

      // 2. Fetch activity stats in parallel
      final futures = <Future>[];

      // Bookings (tenant) or landlord bookings
      futures.add(
        FirebaseFirestore.instance
            .collection('bookings')
            .where(
              role == 'landlord' ? 'landlordId' : 'tenantId',
              isEqualTo: widget.userId,
            )
            .get()
            .then((s) {
          int active = 0;
          for (var d in s.docs) {
            final data =
                d.data() as Map<String, dynamic>? ?? {};
            if (data['status'] == 'Accepted') active++;
          }
          if (mounted) {
            setState(() {
              _totalBookings = s.docs.length;
              _activeBookings = active;
            });
          }
        }),
      );

      // Properties (landlord only)
      if (role == 'landlord') {
        futures.add(
          FirebaseFirestore.instance
              .collection('properties')
              .where('landlordId', isEqualTo: widget.userId)
              .get()
              .then((s) {
            if (mounted) {
              setState(() => _totalProperties = s.docs.length);
            }
          }),
        );
      }

      // Reviews
      futures.add(
        FirebaseFirestore.instance
            .collection('reviews')
            .where('tenantId', isEqualTo: widget.userId)
            .get()
            .then((s) {
          if (mounted) {
            setState(() => _totalReviews = s.docs.length);
          }
        }),
      );

      // Payments / Transactions
      futures.add(
        FirebaseFirestore.instance
            .collection('transactions')
            .where(
              role == 'landlord' ? 'landlordId' : 'tenantId',
              isEqualTo: widget.userId,
            )
            .get()
            .then((s) {
          int revenue = 0;
          for (var d in s.docs) {
            final data =
                d.data() as Map<String, dynamic>? ?? {};
            if (data['status'] == 'Released') {
              revenue +=
                  int.tryParse(
                          data['amount']?.toString() ?? '0') ??
                      0;
            }
          }
          if (mounted) {
            setState(() {
              _totalPayments = s.docs.length;
              _totalRevenue = revenue;
            });
          }
        }),
      );

      // Complaints
      futures.add(
        FirebaseFirestore.instance
            .collection('complaints')
            .where('tenantId', isEqualTo: widget.userId)
            .get()
            .then((s) {
          if (mounted) {
            setState(() => _totalComplaints = s.docs.length);
          }
        }),
      );

      await Future.wait(futures);

      if (mounted) {
        setState(() {
          _userData = userData;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ✅ Toggle user suspend/activate
  Future<void> _toggleSuspend() async {
    final isSuspended =
        _userData['isSuspended'] as bool? ?? false;
    final action = isSuspended ? 'activate' : 'suspend';

    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(
              isSuspended
                  ? Icons.check_circle_outline
                  : Icons.block,
              color: isSuspended ? Colors.green : Colors.red,
            ),
            const SizedBox(width: 8),
            Text(
              isSuspended ? 'Activate Account' : 'Suspend Account',
              style: TextStyle(
                color: isSuspended ? Colors.green : Colors.red,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        content: Text(
          isSuspended
              ? 'This will restore full access to ${_userData['name'] ?? 'this user'}\'s account.'
              : 'This will block ${_userData['name'] ?? 'this user'} from accessing the platform.',
          style: const TextStyle(height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor:
                  isSuspended ? Colors.green : Colors.red,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            child: Text(
              isSuspended ? 'Activate' : 'Suspend',
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _isUpdating = true);
    await FirebaseFirestore.instance
        .collection('users')
        .doc(widget.userId)
        .update({
      'isSuspended': !isSuspended,
      'suspendedAt': !isSuspended
          ? FieldValue.serverTimestamp()
          : null,
    });

    // Send notification
    await FirebaseFirestore.instance
        .collection('notifications')
        .add({
      'userId': widget.userId,
      'title': isSuspended
          ? 'Account Activated'
          : 'Account Suspended',
      'body': isSuspended
          ? 'Your account has been reactivated. Welcome back!'
          : 'Your account has been suspended. Please contact support.',
      'type': isSuspended ? 'account_activated' : 'account_suspended',
      'isRead': false,
      'createdAt': FieldValue.serverTimestamp(),
    });

    if (mounted) {
      setState(() {
        _userData['isSuspended'] = !isSuspended;
        _isUpdating = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isSuspended
                ? '${_userData['name'] ?? 'User'} account activated.'
                : '${_userData['name'] ?? 'User'} account suspended.',
          ),
          backgroundColor: isSuspended ? Colors.green : Colors.red,
        ),
      );
    }
  }

  // ✅ Toggle verification status
  Future<void> _toggleVerification() async {
    final isVerified =
        _userData['isVerified'] as bool? ?? false;

    setState(() => _isUpdating = true);
    await FirebaseFirestore.instance
        .collection('users')
        .doc(widget.userId)
        .update({
      'isVerified': !isVerified,
      'verificationStatus':
          !isVerified ? 'verified' : 'pending',
      if (!isVerified)
        'verifiedAt': FieldValue.serverTimestamp(),
    });

    await FirebaseFirestore.instance
        .collection('notifications')
        .add({
      'userId': widget.userId,
      'title': !isVerified
          ? 'Account Verified!'
          : 'Verification Removed',
      'body': !isVerified
          ? 'Your account has been verified by admin.'
          : 'Your account verification has been removed.',
      'type': !isVerified
          ? 'verification_approved'
          : 'verification_removed',
      'isRead': false,
      'createdAt': FieldValue.serverTimestamp(),
    });

    if (mounted) {
      setState(() {
        _userData['isVerified'] = !isVerified;
        _userData['verificationStatus'] =
            !isVerified ? 'verified' : 'pending';
        _isUpdating = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(!isVerified
              ? 'User verified successfully.'
              : 'Verification removed.'),
          backgroundColor:
              !isVerified ? Colors.green : Colors.orange,
        ),
      );
    }
  }

  // ✅ Delete user with confirmation
  Future<void> _deleteUser() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded,
                color: Colors.red),
            SizedBox(width: 8),
            Text('Delete User',
                style: TextStyle(color: Colors.red)),
          ],
        ),
        content: Text(
          'Permanently delete ${_userData['name'] ?? 'this user'}?\n\nThis will delete their account data and cannot be undone.',
          style: const TextStyle(height: 1.5),
        ),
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
                  borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Delete',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.userId)
          .delete();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('User deleted.'),
            backgroundColor: Colors.red,
          ),
        );
        Navigator.pop(context);
      }
    }
  }

  // ✅ Send notification to user
  void _showSendNotificationDialog() {
    final titleCtrl = TextEditingController();
    final bodyCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.notifications_outlined,
                color: Colors.deepPurple),
            SizedBox(width: 8),
            Text('Send Notification',
                style:
                    TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: InputDecoration(
                labelText: 'Title',
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10)),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(
                      color: Colors.deepPurple),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: bodyCtrl,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: 'Message',
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10)),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(
                      color: Colors.deepPurple),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (titleCtrl.text.trim().isEmpty ||
                  bodyCtrl.text.trim().isEmpty) return;
              await FirebaseFirestore.instance
                  .collection('notifications')
                  .add({
                'userId': widget.userId,
                'title': titleCtrl.text.trim(),
                'body': bodyCtrl.text.trim(),
                'type': 'admin_message',
                'isRead': false,
                'createdAt':
                    FieldValue.serverTimestamp(),
              });
              if (context.mounted) {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content:
                        Text('Notification sent.'),
                    backgroundColor: Colors.green,
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.deepPurple,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Send',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(
              color: Colors.deepPurple),
        ),
      );
    }

    final role = _userData['role'] ?? 'tenant';
    final isLandlord = role == 'landlord';
    final isSuspended =
        _userData['isSuspended'] as bool? ?? false;
    final isVerified =
        _userData['isVerified'] as bool? ?? false;

    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: Text(
          _userData['name'] ?? 'User Detail',
          style: const TextStyle(
              color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.deepPurple,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
        actions: [
          // Send notification
          IconButton(
            onPressed: _showSendNotificationDialog,
            icon: const Icon(Icons.notifications_outlined,
                color: Colors.white),
            tooltip: 'Send Notification',
          ),
          // More actions menu
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert,
                color: Colors.white),
            onSelected: (val) {
              if (val == 'suspend') _toggleSuspend();
              if (val == 'verify') _toggleVerification();
              if (val == 'delete') _deleteUser();
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'suspend',
                child: Row(
                  children: [
                    Icon(
                      isSuspended
                          ? Icons.check_circle_outline
                          : Icons.block,
                      color:
                          isSuspended ? Colors.green : Colors.red,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Text(isSuspended
                        ? 'Activate Account'
                        : 'Suspend Account'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'verify',
                child: Row(
                  children: [
                    Icon(
                      isVerified
                          ? Icons.unpublished_outlined
                          : Icons.verified_outlined,
                      color: isVerified
                          ? Colors.orange
                          : Colors.green,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Text(isVerified
                        ? 'Remove Verification'
                        : 'Verify User'),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(Icons.delete_outline,
                        color: Colors.red, size: 18),
                    SizedBox(width: 8),
                    Text('Delete User',
                        style: TextStyle(color: Colors.red)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // ══════════════════════════════
          //  PROFILE HEADER
          // ══════════════════════════════
          _buildProfileHeader(isLandlord, isSuspended, isVerified),

          // ══════════════════════════════
          //  STATS ROW
          // ══════════════════════════════
          _buildStatsRow(isLandlord),

          // ══════════════════════════════
          //  TABS
          // ══════════════════════════════
          Container(
            color: Colors.white,
            child: TabBar(
              controller: _tabController,
              labelColor: Colors.deepPurple,
              unselectedLabelColor: Colors.grey,
              indicatorColor: Colors.deepPurple,
              isScrollable: true,
              labelStyle: const TextStyle(
                  fontWeight: FontWeight.bold, fontSize: 12),
              tabs: [
                const Tab(text: 'Profile'),
                const Tab(text: 'Bookings'),
                if (isLandlord)
                  const Tab(text: 'Properties'),
                if (!isLandlord)
                  const Tab(text: 'Reviews'),
                const Tab(text: 'Payments'),
              ],
            ),
          ),

          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                // Tab 1 — Profile details
                _ProfileTab(
                  data: _userData,
                  userId: widget.userId,
                ),
                // Tab 2 — Bookings
                _UserBookingsTab(
                  userId: widget.userId,
                  role: role,
                ),
                // Tab 3 — Properties (landlord) or Reviews (tenant)
                if (isLandlord)
                  _LandlordPropertiesTab(
                      userId: widget.userId)
                else
                  _TenantReviewsTab(
                      userId: widget.userId),
                // Tab 4 — Payments
                _UserPaymentsTab(
                  userId: widget.userId,
                  role: role,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileHeader(
      bool isLandlord, bool isSuspended, bool isVerified) {
    final name = _userData['name'] ?? 'User';
    final email = _userData['email'] ?? '';
    final image = _userData['profileImage'] ?? '';
    final phone = _userData['phone'] ?? '';
    final joinedAt = _userData['createdAt'];
    String joinedStr = '';
    if (joinedAt is Timestamp) {
      final dt = joinedAt.toDate();
      joinedStr =
          'Joined ${dt.day}/${dt.month}/${dt.year}';
    }

    return Container(
      color: Colors.deepPurple,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
      child: Row(
        children: [
          // Avatar
          Stack(
            children: [
              CircleAvatar(
                radius: 36,
                backgroundColor: Colors.white24,
                backgroundImage: image.isNotEmpty
                    ? NetworkImage(image)
                    : null,
                child: image.isEmpty
                    ? const Icon(Icons.person,
                        color: Colors.white, size: 36)
                    : null,
              ),
              if (isSuspended)
                Positioned(
                  bottom: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: const BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.block,
                        color: Colors.white, size: 14),
                  ),
                )
              else if (isVerified)
                Positioned(
                  bottom: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: const BoxDecoration(
                      color: Colors.green,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.verified,
                        color: Colors.white, size: 14),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold)),
                if (email.isNotEmpty)
                  Text(email,
                      style: const TextStyle(
                          color: Colors.white70, fontSize: 12)),
                if (phone.isNotEmpty)
                  Text(phone,
                      style: const TextStyle(
                          color: Colors.white70, fontSize: 12)),
                if (joinedStr.isNotEmpty)
                  Text(joinedStr,
                      style: const TextStyle(
                          color: Colors.white54, fontSize: 11)),
                const SizedBox(height: 6),
                // Status badges
                Wrap(
                  spacing: 6,
                  children: [
                    _HeaderBadge(
                      label: isLandlord ? 'Landlord' : 'Tenant',
                      color: isLandlord
                          ? Colors.indigo
                          : Colors.teal,
                      icon: isLandlord
                          ? Icons.home_work_outlined
                          : Icons.person_outline,
                    ),
                    if (isVerified)
                      const _HeaderBadge(
                        label: 'Verified',
                        color: Colors.green,
                        icon: Icons.verified,
                      ),
                    if (isSuspended)
                      const _HeaderBadge(
                        label: 'Suspended',
                        color: Colors.red,
                        icon: Icons.block,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsRow(bool isLandlord) {
    return Container(
      color: Colors.deepPurple.shade700,
      padding: const EdgeInsets.symmetric(
          vertical: 12, horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _StatItem(
              label: 'Bookings', value: '$_totalBookings'),
          _StatDivider(),
          if (isLandlord)
            _StatItem(
                label: 'Properties',
                value: '$_totalProperties')
          else
            _StatItem(
                label: 'Reviews', value: '$_totalReviews'),
          _StatDivider(),
          _StatItem(
              label: isLandlord ? 'Revenue' : 'Paid',
              value: _totalRevenue > 0
                  ? 'Rs.${_formatShort(_totalRevenue)}'
                  : '0'),
          _StatDivider(),
          _StatItem(
              label: 'Complaints',
              value: '$_totalComplaints'),
        ],
      ),
    );
  }

  String _formatShort(int val) {
    if (val >= 100000) {
      return '${(val / 100000).toStringAsFixed(1)}L';
    } else if (val >= 1000) {
      return '${(val / 1000).toStringAsFixed(0)}k';
    }
    return '$val';
  }
}

// ══════════════════════════════════════════
//  TAB 1 — PROFILE DETAILS
// ══════════════════════════════════════════
class _ProfileTab extends StatelessWidget {
  final Map<String, dynamic> data;
  final String userId;
  const _ProfileTab({required this.data, required this.userId});

  @override
  Widget build(BuildContext context) {
    final cnicFront = data['cnicFrontImage'] ?? '';
    final cnicBack = data['cnicBackImage'] ?? '';
    final verificationStatus =
        data['verificationStatus'] ?? 'not submitted';
    final rejectionReason = data['rejectionReason'] ?? '';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Personal info
          const _SectionLabel(label: 'Personal Information'),
          const SizedBox(height: 10),
          _InfoCard(rows: [
            _InfoRowData(
                icon: Icons.person_outline,
                label: 'Full Name',
                value: data['name'] ?? 'N/A'),
            _InfoRowData(
                icon: Icons.email_outlined,
                label: 'Email',
                value: data['email'] ?? 'N/A'),
            _InfoRowData(
                icon: Icons.phone_outlined,
                label: 'Phone',
                value: data['phone'] ?? 'N/A'),
            _InfoRowData(
                icon: Icons.credit_card_outlined,
                label: 'CNIC',
                value: data['cnic'] ?? 'N/A'),
            _InfoRowData(
                icon: Icons.work_outline,
                label: 'Occupation',
                value: data['occupation'] ?? 'N/A'),
            _InfoRowData(
                icon: Icons.wc_outlined,
                label: 'Gender',
                value: data['gender'] ?? 'N/A'),
            _InfoRowData(
                icon: Icons.home_outlined,
                label: 'Address',
                value: data['address'] ?? 'N/A'),
            _InfoRowData(
                icon: Icons.emergency_outlined,
                label: 'Emergency Contact',
                value: data['emergencyContact'] ?? 'N/A'),
          ]),

          const SizedBox(height: 20),

          // Verification status
          const _SectionLabel(label: 'Verification Status'),
          const SizedBox(height: 10),
          _VerificationStatusCard(
            status: verificationStatus,
            rejectionReason: rejectionReason,
          ),

          // CNIC documents
          if (cnicFront.isNotEmpty || cnicBack.isNotEmpty) ...[
            const SizedBox(height: 20),
            const _SectionLabel(label: 'CNIC Documents'),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                    child: _DocImage(
                        label: 'CNIC Front',
                        url: cnicFront)),
                const SizedBox(width: 10),
                Expanded(
                    child: _DocImage(
                        label: 'CNIC Back',
                        url: cnicBack)),
              ],
            ),
          ],

          const SizedBox(height: 20),

          // Account settings
          const _SectionLabel(label: 'Account Settings'),
          const SizedBox(height: 10),
          _InfoCard(rows: [
            _InfoRowData(
                icon: Icons.manage_accounts_outlined,
                label: 'Role',
                value:
                    (data['role'] ?? 'tenant').toUpperCase()),
            _InfoRowData(
                icon: Icons.notifications_outlined,
                label: 'Booking Notifications',
                value: (data['bookingNotifications'] ?? true)
                    ? 'On'
                    : 'Off'),
            _InfoRowData(
                icon: Icons.payment_outlined,
                label: 'Payment Notifications',
                value:
                    (data['paymentNotifications'] ?? true)
                        ? 'On'
                        : 'Off'),
          ]),

          const SizedBox(height: 30),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════
//  TAB 2 — USER BOOKINGS
// ══════════════════════════════════════════
class _UserBookingsTab extends StatelessWidget {
  final String userId;
  final String role;
  const _UserBookingsTab(
      {required this.userId, required this.role});

  @override
  Widget build(BuildContext context) {
    final field =
        role == 'landlord' ? 'landlordId' : 'tenantId';

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('bookings')
          .where(field, isEqualTo: userId)
          .orderBy('createdAt', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState ==
            ConnectionState.waiting) {
          return const Center(
              child: CircularProgressIndicator(
                  color: Colors.deepPurple));
        }

        if (!snapshot.hasData ||
            snapshot.data!.docs.isEmpty) {
          return _emptyState('No bookings found.');
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: snapshot.data!.docs.length,
          itemBuilder: (context, index) {
            // ✅ Null-safe
            final data = snapshot.data!.docs[index].data()
                    as Map<String, dynamic>? ??
                {};
            return _BookingRow(data: data, role: role);
          },
        );
      },
    );
  }
}

class _BookingRow extends StatelessWidget {
  final Map<String, dynamic> data;
  final String role;
  const _BookingRow({required this.data, required this.role});

  @override
  Widget build(BuildContext context) {
    final status = data['status'] ?? 'Pending';
    Color statusColor = status == 'Accepted'
        ? Colors.green
        : status == 'Rejected'
            ? Colors.red
            : Colors.orange;

    final createdAt = data['createdAt'];
    String dateStr = '';
    if (createdAt is Timestamp) {
      final dt = createdAt.toDate();
      dateStr = '${dt.day}/${dt.month}/${dt.year}';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  data['propertyTitle'] ?? 'Property',
                  style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: statusColor),
                ),
                child: Text(status,
                    style: TextStyle(
                        fontSize: 11,
                        color: statusColor,
                        fontWeight: FontWeight.w600)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              if (role == 'landlord') ...[
                const Icon(Icons.person_outline,
                    size: 13, color: Colors.grey),
                const SizedBox(width: 3),
                Text(data['tenantName'] ?? 'Tenant',
                    style: const TextStyle(
                        fontSize: 12, color: Colors.grey)),
                const SizedBox(width: 12),
              ],
              const Icon(Icons.calendar_today_outlined,
                  size: 13, color: Colors.grey),
              const SizedBox(width: 3),
              Text(dateStr,
                  style: const TextStyle(
                      fontSize: 12, color: Colors.grey)),
            ],
          ),
          if (data['totalRent'] != null) ...[
            const SizedBox(height: 4),
            Text(
              'Total: Rs. ${data['totalRent']} · ${data['durationMonths'] ?? 0} months',
              style: const TextStyle(
                  fontSize: 12,
                  color: Colors.deepPurple,
                  fontWeight: FontWeight.w600),
            ),
          ],
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════
//  TAB 3A — LANDLORD PROPERTIES
// ══════════════════════════════════════════
class _LandlordPropertiesTab extends StatelessWidget {
  final String userId;
  const _LandlordPropertiesTab({required this.userId});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('properties')
          .where('landlordId', isEqualTo: userId)
          .orderBy('createdAt', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState ==
            ConnectionState.waiting) {
          return const Center(
              child: CircularProgressIndicator(
                  color: Colors.deepPurple));
        }

        if (!snapshot.hasData ||
            snapshot.data!.docs.isEmpty) {
          return _emptyState('No properties listed.');
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: snapshot.data!.docs.length,
          itemBuilder: (context, index) {
            // ✅ Null-safe
            final data = snapshot.data!.docs[index].data()
                    as Map<String, dynamic>? ??
                {};
            return _PropertyRow(data: data);
          },
        );
      },
    );
  }
}

class _PropertyRow extends StatelessWidget {
  final Map<String, dynamic> data;
  const _PropertyRow({required this.data});

  @override
  Widget build(BuildContext context) {
    final images = List<String>.from(data['images'] ?? []);
    final imageUrl = images.isNotEmpty ? images[0] : '';
    final isAvailable =
        data['isAvailable'] as bool? ?? true;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: imageUrl.isNotEmpty
                ? Image.network(imageUrl,
                    width: 60,
                    height: 60,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        _imgPlaceholder())
                : _imgPlaceholder(),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(data['title'] ?? 'Property',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                Text(
                    '${data['area'] ?? ''}, ${data['city'] ?? ''}',
                    style: const TextStyle(
                        color: Colors.grey, fontSize: 11)),
                Text('Rs. ${data['price'] ?? 0}/mo',
                    style: const TextStyle(
                        color: Colors.deepPurple,
                        fontSize: 12,
                        fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(
                horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: isAvailable
                  ? Colors.green.shade50
                  : Colors.red.shade50,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                  color: isAvailable
                      ? Colors.green
                      : Colors.red),
            ),
            child: Text(
              isAvailable ? 'Active' : 'Off',
              style: TextStyle(
                  fontSize: 10,
                  color: isAvailable
                      ? Colors.green
                      : Colors.red,
                  fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _imgPlaceholder() => Container(
        width: 60,
        height: 60,
        color: Colors.deepPurple.shade50,
        child: const Icon(Icons.home,
            color: Colors.deepPurple, size: 24),
      );
}

// ══════════════════════════════════════════
//  TAB 3B — TENANT REVIEWS
// ══════════════════════════════════════════
class _TenantReviewsTab extends StatelessWidget {
  final String userId;
  const _TenantReviewsTab({required this.userId});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('reviews')
          .where('tenantId', isEqualTo: userId)
          .orderBy('createdAt', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState ==
            ConnectionState.waiting) {
          return const Center(
              child: CircularProgressIndicator(
                  color: Colors.deepPurple));
        }

        if (!snapshot.hasData ||
            snapshot.data!.docs.isEmpty) {
          return _emptyState('No reviews given.');
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: snapshot.data!.docs.length,
          itemBuilder: (context, index) {
            // ✅ Null-safe
            final data = snapshot.data!.docs[index].data()
                    as Map<String, dynamic>? ??
                {};
            return _ReviewRow(data: data);
          },
        );
      },
    );
  }
}

class _ReviewRow extends StatelessWidget {
  final Map<String, dynamic> data;
  const _ReviewRow({required this.data});

  @override
  Widget build(BuildContext context) {
    final rating =
        double.tryParse(data['rating']?.toString() ?? '0') ?? 0;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  data['propertyTitle'] ?? 'Property',
                  style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Row(
                children: List.generate(
                    5,
                    (i) => Icon(
                          i < rating.round()
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          color: Colors.amber,
                          size: 14,
                        )),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(data['review'] ?? '',
              style: const TextStyle(
                  fontSize: 12,
                  color: Colors.black87,
                  height: 1.5),
              maxLines: 3,
              overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════
//  TAB 4 — PAYMENTS
// ══════════════════════════════════════════
class _UserPaymentsTab extends StatelessWidget {
  final String userId;
  final String role;
  const _UserPaymentsTab(
      {required this.userId, required this.role});

  @override
  Widget build(BuildContext context) {
    final field =
        role == 'landlord' ? 'landlordId' : 'tenantId';

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('transactions')
          .where(field, isEqualTo: userId)
          .orderBy('createdAt', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState ==
            ConnectionState.waiting) {
          return const Center(
              child: CircularProgressIndicator(
                  color: Colors.deepPurple));
        }

        if (!snapshot.hasData ||
            snapshot.data!.docs.isEmpty) {
          return _emptyState('No payment records found.');
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: snapshot.data!.docs.length,
          itemBuilder: (context, index) {
            // ✅ Null-safe
            final data = snapshot.data!.docs[index].data()
                    as Map<String, dynamic>? ??
                {};
            return _PaymentRow(data: data);
          },
        );
      },
    );
  }
}

class _PaymentRow extends StatelessWidget {
  final Map<String, dynamic> data;
  const _PaymentRow({required this.data});

  @override
  Widget build(BuildContext context) {
    final status = data['status'] ?? 'Pending';
    Color statusColor = status == 'Released'
        ? Colors.green
        : status == 'Refunded'
            ? Colors.blue
            : Colors.orange;

    final createdAt = data['createdAt'];
    String dateStr = '';
    if (createdAt is Timestamp) {
      final dt = createdAt.toDate();
      dateStr = '${dt.day}/${dt.month}/${dt.year}';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: statusColor.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.account_balance_wallet_outlined,
                color: statusColor, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(data['propertyTitle'] ?? 'Property',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                Text(dateStr,
                    style: const TextStyle(
                        fontSize: 11, color: Colors.grey)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('Rs. ${data['amount'] ?? 0}',
                  style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: Colors.deepPurple)),
              Container(
                margin: const EdgeInsets.only(top: 4),
                padding: const EdgeInsets.symmetric(
                    horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                  border:
                      Border.all(color: statusColor),
                ),
                child: Text(status,
                    style: TextStyle(
                        fontSize: 10,
                        color: statusColor,
                        fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════
//  REUSABLE WIDGETS
// ══════════════════════════════════════════

class _HeaderBadge extends StatelessWidget {
  final String label;
  final Color color;
  final IconData icon;
  const _HeaderBadge(
      {required this.label,
      required this.color,
      required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding:
          const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.2),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withOpacity(0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 11),
          const SizedBox(width: 4),
          Text(label,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  final String label, value;
  const _StatItem({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(value,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold)),
        Text(label,
            style: const TextStyle(
                color: Colors.white70, fontSize: 10)),
      ],
    );
  }
}

class _StatDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
        width: 1, height: 30, color: Colors.white24);
  }
}

class _SectionLabel extends StatelessWidget {
  final String label;
  const _SectionLabel({required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
            width: 4,
            height: 16,
            decoration: BoxDecoration(
                color: Colors.deepPurple,
                borderRadius: BorderRadius.circular(2))),
        const SizedBox(width: 8),
        Text(label,
            style: const TextStyle(
                fontSize: 14, fontWeight: FontWeight.bold)),
      ],
    );
  }
}

class _InfoRowData {
  final IconData icon;
  final String label, value;
  _InfoRowData(
      {required this.icon,
      required this.label,
      required this.value});
}

class _InfoCard extends StatelessWidget {
  final List<_InfoRowData> rows;
  const _InfoCard({required this.rows});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: rows.asMap().entries.map((entry) {
          final isLast = entry.key == rows.length - 1;
          final row = entry.value;
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: 14, vertical: 11),
                child: Row(
                  children: [
                    Icon(row.icon,
                        color: Colors.deepPurple, size: 18),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Row(
                        mainAxisAlignment:
                            MainAxisAlignment.spaceBetween,
                        children: [
                          Text(row.label,
                              style: const TextStyle(
                                  color: Colors.grey,
                                  fontSize: 13)),
                          Flexible(
                            child: Text(row.value,
                                textAlign: TextAlign.end,
                                style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight:
                                        FontWeight.w600),
                                maxLines: 2,
                                overflow:
                                    TextOverflow.ellipsis),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (!isLast)
                Divider(
                    height: 1,
                    indent: 44,
                    endIndent: 14,
                    color: Colors.grey.shade100),
            ],
          );
        }).toList(),
      ),
    );
  }
}

class _VerificationStatusCard extends StatelessWidget {
  final String status;
  final String rejectionReason;
  const _VerificationStatusCard(
      {required this.status, required this.rejectionReason});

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
      case 'rejected':
        color = Colors.red;
        icon = Icons.cancel;
        label = 'Rejected';
        break;
      case 'docs_requested':
        color = Colors.blue;
        icon = Icons.file_present_outlined;
        label = 'Documents Requested';
        break;
      case 'pending':
        color = Colors.orange;
        icon = Icons.hourglass_bottom;
        label = 'Pending Review';
        break;
      default:
        color = Colors.grey;
        icon = Icons.help_outline;
        label = 'Not Submitted';
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(width: 10),
              Text(label,
                  style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.bold,
                      fontSize: 14)),
            ],
          ),
          if (rejectionReason.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('Reason: $rejectionReason',
                style: const TextStyle(
                    color: Colors.red,
                    fontSize: 12,
                    height: 1.4)),
          ],
        ],
      ),
    );
  }
}

class _DocImage extends StatelessWidget {
  final String label, url;
  const _DocImage({required this.label, required this.url});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(
                fontSize: 11,
                color: Colors.grey,
                fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        GestureDetector(
          onTap: url.isNotEmpty
              ? () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => Scaffold(
                        backgroundColor: Colors.black,
                        appBar: AppBar(
                            backgroundColor: Colors.black,
                            iconTheme: const IconThemeData(
                                color: Colors.white)),
                        body: Center(
                          child: InteractiveViewer(
                            child: Image.network(url),
                          ),
                        ),
                      ),
                    ),
                  )
              : null,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: url.isNotEmpty
                ? Image.network(url,
                    height: 90,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        _placeholder())
                : _placeholder(),
          ),
        ),
      ],
    );
  }

  Widget _placeholder() => Container(
        height: 90,
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.image_not_supported_outlined,
                color: Colors.grey.shade400, size: 28),
            Text('Not uploaded',
                style: TextStyle(
                    color: Colors.grey.shade400,
                    fontSize: 10)),
          ],
        ),
      );
}

Widget _emptyState(String message) {
  return Center(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.inbox_outlined,
            size: 60, color: Colors.grey.shade300),
        const SizedBox(height: 12),
        Text(message,
            style: const TextStyle(
                color: Colors.grey, fontSize: 14)),
      ],
    ),
  );
}