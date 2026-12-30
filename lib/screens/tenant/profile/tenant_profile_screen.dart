// tenant_profile_screen.dart
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'edit_profile_screen.dart';
import 'my_reviews_screen.dart';
import 'saved_properties_screen.dart';
import 'complaints_disputes_screen.dart';
import 'tenants_settings_screen.dart';
import '../../../loginsignup/login.dart';

class TenantProfileScreen extends StatefulWidget {
  final String tenantName;
  final String tenantImage;

  const TenantProfileScreen({
    Key? key,
    this.tenantName = '',
    this.tenantImage = '',
  }) : super(key: key);

  @override
  State<TenantProfileScreen> createState() => _TenantProfileScreenState();
}

class _TenantProfileScreenState extends State<TenantProfileScreen> {
  String _name = '';
  String _email = '';
  String _phone = '';
  String _address = '';
  String _profileImage = '';
  bool _isLoading = true;

  // Stats
  int _totalBookings = 0;
  int _activeBookings = 0;
  int _savedCount = 0;

  @override
  void initState() {
    super.initState();
    _loadProfileData();
  }

  // ✅ Load all profile data and stats
  Future<void> _loadProfileData() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    try {
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .get();

      final userData = userDoc.data() as Map<String, dynamic>? ?? {};

      final allBookingsSnap = await FirebaseFirestore.instance
          .collection('bookings')
          .where('tenantId', isEqualTo: uid)
          .get();

      final activeBookingsSnap = await FirebaseFirestore.instance
          .collection('bookings')
          .where('tenantId', isEqualTo: uid)
          .where('status', isEqualTo: 'Accepted')
          .get();

      final savedSnap = await FirebaseFirestore.instance
          .collection('saved_properties')
          .where('tenantId', isEqualTo: uid)
          .get();

      if (mounted) {
        setState(() {
          _name = userData['name'] ?? 'Tenant';
          _email = userData['email'] ?? '';
          _phone = userData['phone'] ?? '';
          _address = userData['address'] ?? '';
          _profileImage = userData['profileImage'] ?? '';
          _totalBookings = allBookingsSnap.docs.length;
          _activeBookings = activeBookingsSnap.docs.length;
          _savedCount = savedSnap.docs.length;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ✅ Logout with confirmation
  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16)),
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
            ),
            child: const Text('Logout',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await FirebaseAuth.instance.signOut();

      if (!mounted) return;

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (context) => const LoginScreen(),
        ),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Colors.deepPurple))
          : RefreshIndicator(
              color: Colors.deepPurple,
              onRefresh: _loadProfileData,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: Column(
                  children: [
                    // ══════════════════
                    //  PURPLE HEADER
                    // ══════════════════
                    Container(
                      width: double.infinity,
                      decoration: const BoxDecoration(
                        color: Colors.deepPurple,
                        borderRadius: BorderRadius.only(
                          bottomLeft: Radius.circular(30),
                          bottomRight: Radius.circular(30),
                        ),
                      ),
                      child: SafeArea(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'My Profile',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              const TenantSettingsScreen(),
                                        ),
                                      );
                                    },
                                    icon: const Icon(
                                        Icons.settings_outlined,
                                        color: Colors.white),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              Stack(
                                children: [
                                  CircleAvatar(
                                    radius: 50,
                                    backgroundColor: Colors.white24,
                                    backgroundImage: _profileImage.isNotEmpty
                                        ? NetworkImage(_profileImage)
                                        : null,
                                    child: _profileImage.isEmpty
                                        ? const Icon(Icons.person,
                                            size: 50, color: Colors.white)
                                        : null,
                                  ),
                                  Positioned(
                                    bottom: 0,
                                    right: 0,
                                    child: GestureDetector(
                                      onTap: () async {
                                        await Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) =>
                                                const EditProfileScreen(),
                                          ),
                                        );
                                        _loadProfileData();
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.all(7),
                                        decoration: const BoxDecoration(
                                          color: Colors.white,
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(Icons.edit,
                                            color: Colors.deepPurple, size: 16),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              Text(
                                _name,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              if (_email.isNotEmpty)
                                Text(
                                  _email,
                                  style: const TextStyle(
                                      color: Colors.white70, fontSize: 13),
                                ),
                              const SizedBox(height: 4),
                              if (_phone.isNotEmpty)
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(Icons.phone_outlined,
                                        color: Colors.white70, size: 14),
                                    const SizedBox(width: 4),
                                    Text(
                                      _phone,
                                      style: const TextStyle(
                                          color: Colors.white70, fontSize: 13),
                                    ),
                                  ],
                                ),
                              const SizedBox(height: 4),
                              if (_address.isNotEmpty)
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(Icons.location_on_outlined,
                                        color: Colors.white70, size: 14),
                                    const SizedBox(width: 4),
                                    Flexible(
                                      child: Text(
                                        _address,
                                        style: const TextStyle(
                                            color: Colors.white70,
                                            fontSize: 13),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              const SizedBox(height: 20),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                children: [
                                  _StatBox(value: '$_totalBookings', label: 'Total\nBookings'),
                                  _StatDivider(),
                                  _StatBox(value: '$_activeBookings', label: 'Active\nBookings'),
                                  _StatDivider(),
                                  _StatBox(value: '$_savedCount', label: 'Saved\nProperties'),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    _SectionHeader(title: 'Account'),
                    const SizedBox(height: 8),
                    _ProfileMenuItem(
                      icon: Icons.person_outline,
                      label: 'Edit Profile',
                      subtitle: 'Update your name, phone & image',
                      color: Colors.deepPurple,
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const EditProfileScreen(),
                          ),
                        );
                        _loadProfileData();
                      },
                    ),
                    _ProfileMenuItem(
                      icon: Icons.bookmark_outline,
                      label: 'Saved Properties',
                      subtitle: '$_savedCount properties saved',
                      color: Colors.indigo,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const SavedPropertiesScreen(),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    _SectionHeader(title: 'Activity'),
                    const SizedBox(height: 8),
                    _ProfileMenuItem(
                      icon: Icons.star_outline,
                      label: 'My Reviews',
                      subtitle: 'Reviews you have given',
                      color: Colors.amber,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const MyReviewsScreen(),
                          ),
                        );
                      },
                    ),
                    _ProfileMenuItem(
                      icon: Icons.report_problem_outlined,
                      label: 'Complaints & Disputes',
                      subtitle: 'Raise or track complaints',
                      color: Colors.orange,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const TenantComplaintsDisputesScreen(),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    _SectionHeader(title: 'Preferences'),
                    const SizedBox(height: 8),
                    _ProfileMenuItem(
                      icon: Icons.settings_outlined,
                      label: 'Settings',
                      subtitle: 'Notifications, password & more',
                      color: Colors.blueGrey,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const TenantSettingsScreen(),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Home Rental Marketplace v1.0.0',
                      style: TextStyle(color: Colors.grey.shade400, fontSize: 11),
                    ),
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _logout,
                          icon: const Icon(Icons.logout, color: Colors.red),
                          label: const Text(
                            'Logout',
                            style: TextStyle(
                                color: Colors.red,
                                fontSize: 15,
                                fontWeight: FontWeight.w600),
                          ),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            side: const BorderSide(color: Colors.red),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 30),
                  ],
                ),
              ),
            ),
    );
  }
}

class _StatBox extends StatelessWidget {
  final String value;
  final String label;

  const _StatBox({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white70, fontSize: 11),
        ),
      ],
    );
  }
}

class _StatDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      height: 36,
      width: 1,
      color: Colors.white30,
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          title,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: Colors.grey.shade500,
            letterSpacing: 0.8,
          ),
        ),
      ),
    );
  }
}

class _ProfileMenuItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _ProfileMenuItem({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.shade200,
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color, size: 22),
        ),
        title: Text(
          label,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 14,
            color: Colors.black87,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
        ),
        trailing: Icon(Icons.chevron_right, color: Colors.grey.shade400),
      ),
    );
  }
}