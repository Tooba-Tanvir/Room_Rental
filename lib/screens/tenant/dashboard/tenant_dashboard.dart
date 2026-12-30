// tenant_dashboard.dart
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

// ── Bottom Nav Screens ──
import '../home/tenant_home_screen.dart';
import '../bookings/my_bookings_screen.dart';
import '../messages/tenant_messages_screen.dart';
import '../profile/tenant_profile_screen.dart';

class TenantDashboard extends StatefulWidget {
  const TenantDashboard({Key? key}) : super(key: key);

  @override
  State<TenantDashboard> createState() => _TenantDashboardState();
}

class _TenantDashboardState extends State<TenantDashboard> {
  int _currentIndex = 0;

  // ── Tenant info ──
  String _tenantName = '';
  String _tenantImage = '';
  int _unreadNotifications = 0;
  int _unreadMessages = 0;

  // ✅ FIX: screens stored as a late list, built once after data loads
  List<Widget>? _screens;

  @override
  void initState() {
    super.initState();
    _fetchTenantData();
    _listenUnreadNotifications();
    _listenUnreadMessages();
  }

  // ── Build screens list once (called after profile data is ready) ──
  void _buildScreens() {
    _screens = [
      const TenantHomeScreen(),
      const MyBookingsScreen(),
      const TenantMessagesScreen(),
      TenantProfileScreen(
        tenantName: _tenantName,
        tenantImage: _tenantImage,
      ),
    ];
  }

  // Fetch tenant data, then build screens
  Future<void> _fetchTenantData() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      // No user — still build screens so UI is not stuck on loader
      if (mounted) setState(() => _buildScreens());
      return;
    }

    try {
      final doc =
          await FirebaseFirestore.instance.collection('users').doc(uid).get();

      final data = doc.data() as Map<String, dynamic>? ?? {};

      if (mounted) {
        _tenantName = data['name'] ?? 'Tenant';
        _tenantImage = data['profileImage'] ?? '';
        setState(() => _buildScreens());
      }
    } catch (_) {
      // On error still show UI
      if (mounted) setState(() => _buildScreens());
    }
  }

  // ✅ Listen to unread notifications count
  void _listenUnreadNotifications() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    FirebaseFirestore.instance
        .collection('notifications')
        .where('userId', isEqualTo: uid)
        .where('isRead', isEqualTo: false)
        .snapshots()
        .listen((snapshot) {
      if (mounted) {
        setState(() => _unreadNotifications = snapshot.docs.length);
      }
    });
  }

  // ✅ Listen to unread messages count
  void _listenUnreadMessages() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    FirebaseFirestore.instance
        .collection('conversations')
        .where('tenantId', isEqualTo: uid)
        .where('unreadByTenant', isGreaterThan: 0)
        .snapshots()
        .listen((snapshot) {
      if (mounted) {
        setState(() => _unreadMessages = snapshot.docs.length);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    // ✅ Show loader only until screens are ready (first data fetch)
    if (_screens == null) {
      return const Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: CircularProgressIndicator(color: Colors.deepPurple),
        ),
      );
    }

    return Scaffold(
      // IndexedStack keeps all screens alive (no reload on tab switch)
      body: IndexedStack(
        index: _currentIndex,
        children: _screens!,
      ),
      bottomNavigationBar: _buildBottomNav(),
    );
  }

  // ══════════════════════════════════════════
  //  BOTTOM NAVIGATION BAR
  // ══════════════════════════════════════════
  Widget _buildBottomNav() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.grey.shade300,
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
        selectedItemColor: Colors.deepPurple,
        unselectedItemColor: Colors.grey,
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
        elevation: 0,
        selectedLabelStyle: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 11,
        ),
        unselectedLabelStyle: const TextStyle(fontSize: 11),
        items: [
          // ── Tab 1: Home ──
          const BottomNavigationBarItem(
            icon: Icon(Icons.search_outlined),
            activeIcon: Icon(Icons.home),
            label: 'Home',
          ),

          // ── Tab 2: Bookings ──
          const BottomNavigationBarItem(
            icon: Icon(Icons.bookmark_outline),
            activeIcon: Icon(Icons.bookmark),
            label: 'Bookings',
          ),

          // ── Tab 3: Messages with unread badge ──
          BottomNavigationBarItem(
            icon: _buildBadgeIcon(
              icon: Icons.chat_outlined,
              count: _unreadMessages,
              isActive: false,
            ),
            activeIcon: _buildBadgeIcon(
              icon: Icons.chat,
              count: _unreadMessages,
              isActive: true,
            ),
            label: 'Messages',
          ),

          // ── Tab 5: Profile ──
          BottomNavigationBarItem(
            icon: _tenantImage.isNotEmpty
                ? _buildAvatarIcon(isActive: false)
                : const Icon(Icons.person_outline),
            activeIcon: _tenantImage.isNotEmpty
                ? _buildAvatarIcon(isActive: true)
                : const Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }

  // ══════════════════════════════════════════
  //  BADGE ICON (for messages & notifications)
  // ══════════════════════════════════════════
  Widget _buildBadgeIcon({
    required IconData icon,
    required int count,
    required bool isActive,
  }) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Icon(
          icon,
          color: isActive ? Colors.deepPurple : Colors.grey,
        ),
        if (count > 0)
          Positioned(
            right: -6,
            top: -4,
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: const BoxDecoration(
                color: Colors.red,
                shape: BoxShape.circle,
              ),
              constraints: const BoxConstraints(
                minWidth: 16,
                minHeight: 16,
              ),
              child: Text(
                count > 99 ? '99+' : '$count',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),
      ],
    );
  }

  // ══════════════════════════════════════════
  //  PROFILE AVATAR ICON (bottom nav tab 5)
  // ══════════════════════════════════════════
  Widget _buildAvatarIcon({required bool isActive}) {
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: isActive ? Colors.deepPurple : Colors.grey,
          width: 2,
        ),
        image: DecorationImage(
          image: NetworkImage(_tenantImage),
          fit: BoxFit.cover,
        ),
      ),
    );
  }
}
