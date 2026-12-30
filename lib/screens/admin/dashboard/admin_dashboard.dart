import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../complaints/admin_complaints_disputes.dart';
import '../profile/admin_profile_settings.dart';

// =====================
// AdminDashboard - Root scaffold with bottom navigation
// Manages switching between Dashboard, Complaints, and Profile screens
// =====================
class AdminDashboard extends StatefulWidget {
  const AdminDashboard({Key? key}) : super(key: key);

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  int _currentIndex = 0;

  final List<Widget> _screens = [
    const AdminHomeScreen(),
    const AdminComplaintsDisputesScreen(),
    const AdminProfileSettingsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _screens[_currentIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
        selectedItemColor: Colors.deepPurple,
        unselectedItemColor: Colors.grey,
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.dashboard_outlined),
            activeIcon: Icon(Icons.dashboard),
            label: 'Dashboard',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.report_problem_outlined),
            activeIcon: Icon(Icons.report_problem),
            label: 'Complaints',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            activeIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

// =====================
// AdminHomeScreen - Main dashboard content
// Handles view switching between overview and detail sections
// =====================
class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({Key? key}) : super(key: key);

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  // 'overview' | 'users' | 'properties' | 'bookings' | 'payments' | 'complaints' | 'verify'
  String _currentView = 'overview';

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';

    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(uid),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 10),

                    // 1. PLATFORM OVERVIEW — shown only on overview screen
                    if (_currentView == 'overview') ...[
                      const Text(
                        'Platform Overview',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      // AdminSummaryCards built directly below in this file
                      const AdminSummaryCards(),
                      const SizedBox(height: 24),
                    ],

                    // 2. QUICK ACTIONS GRID — always visible
                    const Text(
                      'Quick Actions',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildQuickActionsGrid(),
                    const SizedBox(height: 24),

                    // 3. DYNAMIC DETAIL LIST — shown when a quick action is tapped
                    if (_currentView != 'overview') _buildDetailView(),

                    const SizedBox(height: 30),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Header ──────────────────────────────────────────────────────────────
  // Fetches admin name and avatar from Firestore
  // Shows back button when inside a detail view
  Widget _buildHeader(String uid) {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: FutureBuilder<DocumentSnapshot>(
        future: FirebaseFirestore.instance.collection('users').doc(uid).get(),
        builder: (context, snapshot) {
          // Safely cast only when data is available
          final data = snapshot.hasData
              ? snapshot.data!.data() as Map<String, dynamic>?
              : null;
          final name = (data?['name'] ?? 'Admin') as String;
          final image = (data?['profileImage'] ?? '') as String;

          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Back button — only visible inside a detail view
                  if (_currentView != 'overview')
                    GestureDetector(
                      onTap: () => setState(() => _currentView = 'overview'),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.arrow_back_ios,
                            size: 14,
                            color: Colors.deepPurple,
                          ),
                          Text(
                            ' Back to Overview',
                            style: TextStyle(
                              color: Colors.deepPurple,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    'Welcome back,',
                    style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
                  ),
                  Text(
                    name,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Colors.deepPurple,
                    ),
                  ),
                ],
              ),
              // Admin avatar — network image or placeholder
              CircleAvatar(
                radius: 26,
                backgroundColor: Colors.deepPurple.shade100,
                backgroundImage: image.isNotEmpty ? NetworkImage(image) : null,
                child: image.isEmpty
                    ? const Icon(Icons.person, color: Colors.deepPurple)
                    : null,
              ),
            ],
          );
        },
      ),
    );
  }

  // ── Quick Actions Grid ───────────────────────────────────────────────────
  // 3-column grid — each card switches _currentView or navigates to a tab
  Widget _buildQuickActionsGrid() {
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      children: [
        _QuickActionCard(
          icon: Icons.people_outline,
          label: 'Users',
          color: Colors.deepPurple,
          onTap: () => setState(() => _currentView = 'users'),
        ),
        _QuickActionCard(
          icon: Icons.home_work_outlined,
          label: 'Properties',
          color: Colors.teal,
          onTap: () => setState(() => _currentView = 'properties'),
        ),
        _QuickActionCard(
          icon: Icons.bookmark_outline,
          label: 'Bookings',
          color: Colors.orange,
          onTap: () => setState(() => _currentView = 'bookings'),
        ),
        _QuickActionCard(
          icon: Icons.account_balance_wallet_outlined,
          label: 'Payments',
          color: Colors.green,
          onTap: () => setState(() => _currentView = 'payments'),
        ),
        _QuickActionCard(
          icon: Icons.report_problem_outlined,
          label: 'Complaints',
          color: Colors.red,
          // Navigates to Complaints tab (index 1) via bottom nav
          onTap: () {
            final dashboard = context
                .findAncestorStateOfType<_AdminDashboardState>();
            dashboard?.setState(() => dashboard._currentIndex = 1);
          },
        ),
        _QuickActionCard(
          icon: Icons.verified_user_outlined,
          label: 'Verify',
          color: Colors.blue,
          onTap: () => setState(() => _currentView = 'verify'),
        ),
      ],
    );
  }

  // ── Detail View Router ───────────────────────────────────────────────────
  // Maps _currentView to the correct Firestore collection and card widget
  Widget _buildDetailView() {
    switch (_currentView) {
      case 'users':
        return _buildSectionList(
          'Users List',
          'users',
          (data) => _RecentUserCard(data: data),
        );
      case 'properties':
        return _buildSectionList(
          'All Properties',
          'properties',
          (data) => _RecentPropertyCard(data: data),
        );
      case 'bookings':
        return _buildSectionList(
          'All Bookings',
          'bookings',
          (data) => _RecentBookingCard(data: data),
        );
      case 'payments':
        return _buildSectionList(
          'Transactions',
          'transactions',
          (data) => _RecentTransactionCard(data: data),
        );
      case 'complaints':
        return _buildSectionList(
          'System Complaints',
          'complaints',
          (data) => _RecentComplaintCard(data: data),
        );
      case 'verify':
        // Only show users who have not yet been verified
        return _buildSectionList(
          'Verification Requests',
          'users',
          (data) => _RecentUserCard(data: data),
          query: FirebaseFirestore.instance
              .collection('users')
              .where('isVerified', isEqualTo: false),
        );
      default:
        return const SizedBox();
    }
  }

  // ── Generic Section List Builder ─────────────────────────────────────────
  // Streams a Firestore collection (or filtered query) and renders each doc
  Widget _buildSectionList(
    String title,
    String collection,
    Widget Function(Map<String, dynamic>) cardBuilder, {
    Query? query,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        StreamBuilder<QuerySnapshot>(
          stream:
              query?.snapshots() ??
              FirebaseFirestore.instance.collection(collection).snapshots(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
              return const Text('No records found.');
            }
            return ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: snapshot.data!.docs.length,
              itemBuilder: (context, index) {
                final data =
                    snapshot.data!.docs[index].data() as Map<String, dynamic>;
                return cardBuilder(data);
              },
            );
          },
        ),
      ],
    );
  }
}

// =====================
// AdminSummaryCards - Live platform stats from Firestore
// Shows count tiles: Users, Properties, Bookings, Transactions
// Public class — can be imported separately if needed
// =====================
class AdminSummaryCards extends StatelessWidget {
  const AdminSummaryCards({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Row 1 — Users & Properties
        Row(
          children: [
            Expanded(
              child: _SummaryCard(
                icon: Icons.people_outline,
                iconColor: Colors.deepPurple,
                bgColor: Colors.deepPurple.shade50,
                label: 'Total Users',
                stream: FirebaseFirestore.instance
                    .collection('users')
                    .snapshots(),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _SummaryCard(
                icon: Icons.home_work_outlined,
                iconColor: Colors.teal,
                bgColor: Colors.teal.shade50,
                label: 'Total Properties',
                stream: FirebaseFirestore.instance
                    .collection('properties')
                    .snapshots(),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Row 2 — Bookings & Transactions
        Row(
          children: [
            Expanded(
              child: _SummaryCard(
                icon: Icons.bookmark_outline,
                iconColor: Colors.orange,
                bgColor: Colors.orange.shade50,
                label: 'Total Bookings',
                stream: FirebaseFirestore.instance
                    .collection('bookings')
                    .snapshots(),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _SummaryCard(
                icon: Icons.account_balance_wallet_outlined,
                iconColor: Colors.green,
                bgColor: Colors.green.shade50,
                label: 'Transactions',
                stream: FirebaseFirestore.instance
                    .collection('transactions')
                    .snapshots(),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// =====================
// _SummaryCard - Single live-count stat tile using StreamBuilder
// Updates in real time as Firestore data changes
// =====================
class _SummaryCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color bgColor;
  final String label;
  final Stream<QuerySnapshot> stream;

  const _SummaryCard({
    required this.icon,
    required this.iconColor,
    required this.bgColor,
    required this.label,
    required this.stream,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: stream,
      builder: (context, snapshot) {
        // Show live count or 0 while loading
        final count = snapshot.hasData ? snapshot.data!.docs.length : 0;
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
              // Icon with colored background
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: iconColor, size: 22),
              ),
              const SizedBox(height: 12),
              // Live count number
              Text(
                '$count',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: iconColor,
                ),
              ),
              // Label below count
              Text(
                label,
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
            ],
          ),
        );
      },
    );
  }
}

// =====================
// _QuickActionCard - Tappable grid tile for quick navigation
// =====================
class _QuickActionCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickActionCard({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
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
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

// =====================
// Card Widgets - Each renders one Firestore document
// =====================

// Displays a single user (name, email, role, avatar)
class _RecentUserCard extends StatelessWidget {
  final Map<String, dynamic> data;
  const _RecentUserCard({required this.data});

  @override
  Widget build(BuildContext context) {
    final role = data['role'] ?? 'tenant';
    final image = (data['profileImage'] ?? '') as String;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundImage: image.isNotEmpty ? NetworkImage(image) : null,
            child: image.isEmpty ? const Icon(Icons.person) : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  data['name'] ?? 'Unknown',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  data['email'] ?? '',
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
          ),
          Chip(
            label: Text(role, style: const TextStyle(fontSize: 10)),
            backgroundColor: Colors.deepPurple.shade50,
          ),
        ],
      ),
    );
  }
}

// Displays a single property (title, address, price)
class _RecentPropertyCard extends StatelessWidget {
  final Map<String, dynamic> data;
  const _RecentPropertyCard({required this.data});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: ListTile(
        leading: const Icon(Icons.home_work, color: Colors.teal),
        title: Text(
          data['title'] ?? 'No Title',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(data['address'] ?? 'No Address'),
        trailing: Text(
          'Rs. ${data['price'] ?? '0'}',
          style: const TextStyle(
            color: Colors.green,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}

// Displays a single booking (property title, status)
class _RecentBookingCard extends StatelessWidget {
  final Map<String, dynamic> data;
  const _RecentBookingCard({required this.data});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: ListTile(
        leading: const Icon(Icons.calendar_today, color: Colors.orange),
        title: Text(
          data['propertyTitle'] ?? 'Booking',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(data['status'] ?? 'Pending'),
      ),
    );
  }
}

// Displays a single transaction (amount, status)
class _RecentTransactionCard extends StatelessWidget {
  final Map<String, dynamic> data;
  const _RecentTransactionCard({required this.data});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: ListTile(
        leading: const Icon(Icons.account_balance_wallet, color: Colors.green),
        title: Text(
          'Amount: Rs. ${data['amount'] ?? 0}',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(data['status'] ?? 'Completed'),
      ),
    );
  }
}

// Displays a single complaint (title, status)
class _RecentComplaintCard extends StatelessWidget {
  final Map<String, dynamic> data;
  const _RecentComplaintCard({required this.data});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: ListTile(
        leading: const Icon(Icons.warning_amber_rounded, color: Colors.red),
        title: Text(
          data['title'] ?? 'Complaint',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(data['status'] ?? 'Open'),
      ),
    );
  }
}
