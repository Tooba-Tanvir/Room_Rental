// admin_reports_analytics_screen.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AdminReportsAnalyticsScreen extends StatefulWidget {
  const AdminReportsAnalyticsScreen({Key? key}) : super(key: key);

  @override
  State<AdminReportsAnalyticsScreen> createState() =>
      _AdminReportsAnalyticsScreenState();
}

class _AdminReportsAnalyticsScreenState
    extends State<AdminReportsAnalyticsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // ── Overview stats ──
  int _totalUsers = 0;
  int _totalLandlords = 0;
  int _totalTenants = 0;
  int _totalProperties = 0;
  int _availableProperties = 0;
  int _totalBookings = 0;
  int _pendingBookings = 0;
  int _acceptedBookings = 0;
  int _rejectedBookings = 0;
  int _totalRevenue = 0;
  int _totalReviews = 0;
  double _avgRating = 0.0;
  int _totalComplaints = 0;
  int _resolvedComplaints = 0;

  // ── Monthly data for bar chart ──
  Map<String, int> _monthlyBookings = {};
  Map<String, int> _monthlyRevenue = {};

  // ── Property type breakdown ──
  Map<String, int> _propertyTypeBreakdown = {};

  // ── City breakdown ──
  Map<String, int> _cityBreakdown = {};

  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _loadAllAnalytics();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // ✅ Load all analytics from Firestore
  Future<void> _loadAllAnalytics() async {
    setState(() => _isLoading = true);

    try {
      await Future.wait([
        _loadUserStats(),
        _loadPropertyStats(),
        _loadBookingStats(),
        _loadRevenueStats(),
        _loadReviewStats(),
        _loadComplaintStats(),
      ]);

      if (mounted) setState(() => _isLoading = false);
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ✅ Users
  Future<void> _loadUserStats() async {
    final snap = await FirebaseFirestore.instance
        .collection('users')
        .get();

    int landlords = 0;
    int tenants = 0;
    for (var doc in snap.docs) {
      // ✅ Null-safe
      final data = doc.data() as Map<String, dynamic>? ?? {};
      final role = data['role']?.toString() ?? '';
      if (role == 'landlord') landlords++;
      if (role == 'tenant') tenants++;
    }

    if (mounted) {
      setState(() {
        _totalUsers = snap.docs.length;
        _totalLandlords = landlords;
        _totalTenants = tenants;
      });
    }
  }

  // ✅ Properties
  Future<void> _loadPropertyStats() async {
    final snap = await FirebaseFirestore.instance
        .collection('properties')
        .get();

    int available = 0;
    final Map<String, int> typeMap = {};
    final Map<String, int> cityMap = {};

    for (var doc in snap.docs) {
      // ✅ Null-safe
      final data = doc.data() as Map<String, dynamic>? ?? {};
      if (data['isAvailable'] == true) available++;

      final type = data['type']?.toString() ?? 'Other';
      typeMap[type] = (typeMap[type] ?? 0) + 1;

      final city = data['city']?.toString() ?? 'Unknown';
      cityMap[city] = (cityMap[city] ?? 0) + 1;
    }

    // Sort city map by count descending, take top 6
    final sortedCities = cityMap.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topCities = Map.fromEntries(
        sortedCities.take(6));

    if (mounted) {
      setState(() {
        _totalProperties = snap.docs.length;
        _availableProperties = available;
        _propertyTypeBreakdown = typeMap;
        _cityBreakdown = topCities;
      });
    }
  }

  // ✅ Bookings + monthly trend
  Future<void> _loadBookingStats() async {
    final snap = await FirebaseFirestore.instance
        .collection('bookings')
        .get();

    int pending = 0;
    int accepted = 0;
    int rejected = 0;
    final Map<String, int> monthly = {};

    for (var doc in snap.docs) {
      // ✅ Null-safe
      final data = doc.data() as Map<String, dynamic>? ?? {};
      final status = data['status']?.toString() ?? '';
      if (status == 'Pending') pending++;
      if (status == 'Accepted') accepted++;
      if (status == 'Rejected') rejected++;

      // Monthly grouping
      final createdAt = data['createdAt'];
      if (createdAt is Timestamp) {
        final dt = createdAt.toDate();
        final key = _monthKey(dt);
        monthly[key] = (monthly[key] ?? 0) + 1;
      }
    }

    // Sort monthly by date
    final sortedMonthly = _sortMonthlyMap(monthly);

    if (mounted) {
      setState(() {
        _totalBookings = snap.docs.length;
        _pendingBookings = pending;
        _acceptedBookings = accepted;
        _rejectedBookings = rejected;
        _monthlyBookings = sortedMonthly;
      });
    }
  }

  // ✅ Revenue from transactions
  Future<void> _loadRevenueStats() async {
    final snap = await FirebaseFirestore.instance
        .collection('transactions')
        .where('status', isEqualTo: 'Released')
        .get();

    int total = 0;
    final Map<String, int> monthly = {};

    for (var doc in snap.docs) {
      // ✅ Null-safe
      final data = doc.data() as Map<String, dynamic>? ?? {};
      final amount =
          int.tryParse(data['amount']?.toString() ?? '0') ?? 0;
      total += amount;

      final createdAt = data['createdAt'];
      if (createdAt is Timestamp) {
        final dt = createdAt.toDate();
        final key = _monthKey(dt);
        monthly[key] = (monthly[key] ?? 0) + amount;
      }
    }

    final sortedMonthly = _sortMonthlyMap(monthly);

    if (mounted) {
      setState(() {
        _totalRevenue = total;
        _monthlyRevenue = sortedMonthly;
      });
    }
  }

  // ✅ Reviews
  Future<void> _loadReviewStats() async {
    final snap = await FirebaseFirestore.instance
        .collection('reviews')
        .get();

    double totalRating = 0;
    for (var doc in snap.docs) {
      // ✅ Null-safe
      final data = doc.data() as Map<String, dynamic>? ?? {};
      totalRating +=
          double.tryParse(data['rating']?.toString() ?? '0') ?? 0;
    }

    if (mounted) {
      setState(() {
        _totalReviews = snap.docs.length;
        _avgRating = snap.docs.isNotEmpty
            ? totalRating / snap.docs.length
            : 0.0;
      });
    }
  }

  // ✅ Complaints
  Future<void> _loadComplaintStats() async {
    final snap = await FirebaseFirestore.instance
        .collection('complaints')
        .get();

    int resolved = 0;
    for (var doc in snap.docs) {
      // ✅ Null-safe
      final data = doc.data() as Map<String, dynamic>? ?? {};
      if (data['status']?.toString() == 'Resolved') resolved++;
    }

    if (mounted) {
      setState(() {
        _totalComplaints = snap.docs.length;
        _resolvedComplaints = resolved;
      });
    }
  }

  // ── Month key helper ──
  String _monthKey(DateTime dt) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${months[dt.month - 1]} ${dt.year}';
  }

  // ── Sort monthly map by date ──
  Map<String, int> _sortMonthlyMap(Map<String, int> map) {
    const monthOrder = {
      'Jan': 1, 'Feb': 2, 'Mar': 3, 'Apr': 4,
      'May': 5, 'Jun': 6, 'Jul': 7, 'Aug': 8,
      'Sep': 9, 'Oct': 10, 'Nov': 11, 'Dec': 12
    };

    final entries = map.entries.toList()
      ..sort((a, b) {
        final aParts = a.key.split(' ');
        final bParts = b.key.split(' ');
        final aYear = int.tryParse(aParts.last) ?? 0;
        final bYear = int.tryParse(bParts.last) ?? 0;
        if (aYear != bYear) return aYear.compareTo(bYear);
        final aMonth = monthOrder[aParts.first] ?? 0;
        final bMonth = monthOrder[bParts.first] ?? 0;
        return aMonth.compareTo(bMonth);
      });

    // Take last 6 months
    final recent = entries.length > 6
        ? entries.sublist(entries.length - 6)
        : entries;
    return Map.fromEntries(recent);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: const Text(
          'Reports & Analytics',
          style: TextStyle(
              color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.deepPurple,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
        actions: [
          IconButton(
            onPressed: _loadAllAnalytics,
            icon: const Icon(Icons.refresh, color: Colors.white),
            tooltip: 'Refresh',
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          isScrollable: true,
          labelStyle: const TextStyle(
              fontWeight: FontWeight.bold, fontSize: 12),
          tabs: const [
            Tab(text: 'Overview'),
            Tab(text: 'Bookings'),
            Tab(text: 'Revenue'),
            Tab(text: 'Properties'),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(
                      color: Colors.deepPurple),
                  SizedBox(height: 16),
                  Text('Loading analytics...',
                      style: TextStyle(color: Colors.grey)),
                ],
              ),
            )
          : TabBarView(
              controller: _tabController,
              children: [
                _OverviewTab(
                  totalUsers: _totalUsers,
                  totalLandlords: _totalLandlords,
                  totalTenants: _totalTenants,
                  totalProperties: _totalProperties,
                  availableProperties: _availableProperties,
                  totalBookings: _totalBookings,
                  acceptedBookings: _acceptedBookings,
                  totalRevenue: _totalRevenue,
                  totalReviews: _totalReviews,
                  avgRating: _avgRating,
                  totalComplaints: _totalComplaints,
                  resolvedComplaints: _resolvedComplaints,
                ),
                _BookingsTab(
                  totalBookings: _totalBookings,
                  pendingBookings: _pendingBookings,
                  acceptedBookings: _acceptedBookings,
                  rejectedBookings: _rejectedBookings,
                  monthlyData: _monthlyBookings,
                ),
                _RevenueTab(
                  totalRevenue: _totalRevenue,
                  monthlyData: _monthlyRevenue,
                ),
                _PropertiesTab(
                  totalProperties: _totalProperties,
                  availableProperties: _availableProperties,
                  typeBreakdown: _propertyTypeBreakdown,
                  cityBreakdown: _cityBreakdown,
                ),
              ],
            ),
    );
  }
}

// ══════════════════════════════════════════
//  TAB 1 — OVERVIEW
// ══════════════════════════════════════════
class _OverviewTab extends StatelessWidget {
  final int totalUsers, totalLandlords, totalTenants;
  final int totalProperties, availableProperties;
  final int totalBookings, acceptedBookings;
  final int totalRevenue, totalReviews;
  final double avgRating;
  final int totalComplaints, resolvedComplaints;

  const _OverviewTab({
    required this.totalUsers,
    required this.totalLandlords,
    required this.totalTenants,
    required this.totalProperties,
    required this.availableProperties,
    required this.totalBookings,
    required this.acceptedBookings,
    required this.totalRevenue,
    required this.totalReviews,
    required this.avgRating,
    required this.totalComplaints,
    required this.resolvedComplaints,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Section: Users ──
          _SectionHeader(
              title: 'Users',
              icon: Icons.people_outline),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _KpiCard(
                  title: 'Total Users',
                  value: '$totalUsers',
                  icon: Icons.people,
                  color: Colors.deepPurple,
                  subtitle: 'Registered accounts',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _KpiCard(
                  title: 'Landlords',
                  value: '$totalLandlords',
                  icon: Icons.home_work_outlined,
                  color: Colors.indigo,
                  subtitle: 'Property owners',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _KpiCard(
            title: 'Tenants',
            value: '$totalTenants',
            icon: Icons.person_outline,
            color: Colors.teal,
            subtitle: 'Registered tenants',
            wide: true,
          ),

          const SizedBox(height: 20),

          // ── Section: Properties ──
          _SectionHeader(
              title: 'Properties',
              icon: Icons.home_outlined),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _KpiCard(
                  title: 'Total',
                  value: '$totalProperties',
                  icon: Icons.home,
                  color: Colors.blue,
                  subtitle: 'All listings',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _KpiCard(
                  title: 'Available',
                  value: '$availableProperties',
                  icon: Icons.check_circle_outline,
                  color: Colors.green,
                  subtitle: 'Ready to rent',
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          // ── Section: Bookings ──
          _SectionHeader(
              title: 'Bookings',
              icon: Icons.bookmark_outline),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _KpiCard(
                  title: 'Total',
                  value: '$totalBookings',
                  icon: Icons.bookmark,
                  color: Colors.orange,
                  subtitle: 'All requests',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _KpiCard(
                  title: 'Accepted',
                  value: '$acceptedBookings',
                  icon: Icons.check_circle,
                  color: Colors.green,
                  subtitle: 'Active rentals',
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          // ── Section: Revenue ──
          _SectionHeader(
              title: 'Revenue',
              icon: Icons.account_balance_wallet_outlined),
          const SizedBox(height: 10),
          _KpiCard(
            title: 'Total Revenue',
            value: 'Rs. ${_formatAmount(totalRevenue)}',
            icon: Icons.payments_outlined,
            color: Colors.green,
            subtitle: 'From released payments',
            wide: true,
            large: true,
          ),

          const SizedBox(height: 20),

          // ── Section: Reviews ──
          _SectionHeader(
              title: 'Reviews & Ratings',
              icon: Icons.star_outline),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _KpiCard(
                  title: 'Total Reviews',
                  value: '$totalReviews',
                  icon: Icons.rate_review_outlined,
                  color: Colors.amber,
                  subtitle: 'All reviews',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _KpiCard(
                  title: 'Avg Rating',
                  value: avgRating.toStringAsFixed(1),
                  icon: Icons.star_rounded,
                  color: Colors.orange,
                  subtitle: 'Out of 5.0',
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          // ── Section: Complaints ──
          _SectionHeader(
              title: 'Complaints',
              icon: Icons.report_problem_outlined),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _KpiCard(
                  title: 'Total',
                  value: '$totalComplaints',
                  icon: Icons.report_outlined,
                  color: Colors.red,
                  subtitle: 'All complaints',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _KpiCard(
                  title: 'Resolved',
                  value: '$resolvedComplaints',
                  icon: Icons.check_circle_outline,
                  color: Colors.green,
                  subtitle: 'Closed cases',
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          // ── Resolution rate progress ──
          if (totalComplaints > 0)
            _ProgressCard(
              title: 'Complaint Resolution Rate',
              value: resolvedComplaints / totalComplaints,
              label:
                  '${((resolvedComplaints / totalComplaints) * 100).toStringAsFixed(0)}%',
              color: Colors.green,
            ),

          const SizedBox(height: 30),
        ],
      ),
    );
  }

  String _formatAmount(int amount) {
    if (amount >= 10000000) {
      return '${(amount / 10000000).toStringAsFixed(1)} Cr';
    } else if (amount >= 100000) {
      return '${(amount / 100000).toStringAsFixed(1)} L';
    } else if (amount >= 1000) {
      return '${(amount / 1000).toStringAsFixed(1)}k';
    }
    return '$amount';
  }
}

// ══════════════════════════════════════════
//  TAB 2 — BOOKINGS
// ══════════════════════════════════════════
class _BookingsTab extends StatelessWidget {
  final int totalBookings, pendingBookings,
      acceptedBookings, rejectedBookings;
  final Map<String, int> monthlyData;

  const _BookingsTab({
    required this.totalBookings,
    required this.pendingBookings,
    required this.acceptedBookings,
    required this.rejectedBookings,
    required this.monthlyData,
  });

  @override
  Widget build(BuildContext context) {
    final cancelledOrOther = totalBookings -
        pendingBookings -
        acceptedBookings -
        rejectedBookings;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Status breakdown
          const _SectionHeader(
              title: 'Booking Status Breakdown',
              icon: Icons.pie_chart_outline),
          const SizedBox(height: 12),

          // Status cards
          Row(
            children: [
              Expanded(
                child: _StatusCountCard(
                  label: 'Pending',
                  count: pendingBookings,
                  total: totalBookings,
                  color: Colors.orange,
                  icon: Icons.hourglass_bottom,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatusCountCard(
                  label: 'Accepted',
                  count: acceptedBookings,
                  total: totalBookings,
                  color: Colors.green,
                  icon: Icons.check_circle,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _StatusCountCard(
                  label: 'Rejected',
                  count: rejectedBookings,
                  total: totalBookings,
                  color: Colors.red,
                  icon: Icons.cancel,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatusCountCard(
                  label: 'Other',
                  count: cancelledOrOther < 0
                      ? 0
                      : cancelledOrOther,
                  total: totalBookings,
                  color: Colors.grey,
                  icon: Icons.more_horiz,
                ),
              ),
            ],
          ),

          const SizedBox(height: 24),

          // Acceptance rate
          if (totalBookings > 0) ...[
            const _SectionHeader(
                title: 'Acceptance Rate',
                icon: Icons.trending_up),
            const SizedBox(height: 12),
            _ProgressCard(
              title: 'Bookings Accepted',
              value: acceptedBookings / totalBookings,
              label:
                  '${((acceptedBookings / totalBookings) * 100).toStringAsFixed(0)}%',
              color: Colors.green,
            ),
            const SizedBox(height: 8),
            _ProgressCard(
              title: 'Bookings Rejected',
              value: rejectedBookings / totalBookings,
              label:
                  '${((rejectedBookings / totalBookings) * 100).toStringAsFixed(0)}%',
              color: Colors.red,
            ),
          ],

          const SizedBox(height: 24),

          // Monthly trend bar chart
          if (monthlyData.isNotEmpty) ...[
            const _SectionHeader(
                title: 'Monthly Booking Trend',
                icon: Icons.bar_chart),
            const SizedBox(height: 12),
            _BarChart(
              data: monthlyData,
              color: Colors.deepPurple,
              valuePrefix: '',
            ),
          ],

          const SizedBox(height: 30),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════
//  TAB 3 — REVENUE
// ══════════════════════════════════════════
class _RevenueTab extends StatelessWidget {
  final int totalRevenue;
  final Map<String, int> monthlyData;

  const _RevenueTab({
    required this.totalRevenue,
    required this.monthlyData,
  });

  @override
  Widget build(BuildContext context) {
    // Calculate max and min month
    int maxRevenue = 0;
    String maxMonth = '';
    for (var entry in monthlyData.entries) {
      if (entry.value > maxRevenue) {
        maxRevenue = entry.value;
        maxMonth = entry.key;
      }
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Total revenue hero card
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Colors.deepPurple, Colors.indigo],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.account_balance_wallet,
                        color: Colors.white70, size: 20),
                    SizedBox(width: 8),
                    Text('Total Platform Revenue',
                        style: TextStyle(
                            color: Colors.white70,
                            fontSize: 13)),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'Rs. ${_formatFull(totalRevenue)}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'From all released transactions',
                  style: TextStyle(
                      color: Colors.white60, fontSize: 12),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Peak month
          if (maxMonth.isNotEmpty) ...[
            const _SectionHeader(
                title: 'Peak Revenue Month',
                icon: Icons.emoji_events_outlined),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                borderRadius: BorderRadius.circular(14),
                border:
                    Border.all(color: Colors.amber.shade200),
              ),
              child: Row(
                children: [
                  const Icon(Icons.star_rounded,
                      color: Colors.amber, size: 32),
                  const SizedBox(width: 14),
                  Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      Text(maxMonth,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          )),
                      Text(
                          'Rs. ${_formatFull(maxRevenue)} earned',
                          style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 13)),
                    ],
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 20),

          // Monthly revenue bar chart
          if (monthlyData.isNotEmpty) ...[
            const _SectionHeader(
                title: 'Monthly Revenue Trend',
                icon: Icons.show_chart),
            const SizedBox(height: 12),
            _BarChart(
              data: monthlyData,
              color: Colors.green,
              valuePrefix: 'Rs.',
              formatShort: true,
            ),
          ],

          const SizedBox(height: 30),
        ],
      ),
    );
  }

  String _formatFull(int amount) {
    if (amount >= 10000000) {
      return '${(amount / 10000000).toStringAsFixed(2)} Crore';
    } else if (amount >= 100000) {
      return '${(amount / 100000).toStringAsFixed(2)} Lakh';
    } else if (amount >= 1000) {
      return '${(amount / 1000).toStringAsFixed(1)}k';
    }
    return '$amount';
  }
}

// ══════════════════════════════════════════
//  TAB 4 — PROPERTIES
// ══════════════════════════════════════════
class _PropertiesTab extends StatelessWidget {
  final int totalProperties, availableProperties;
  final Map<String, int> typeBreakdown;
  final Map<String, int> cityBreakdown;

  const _PropertiesTab({
    required this.totalProperties,
    required this.availableProperties,
    required this.typeBreakdown,
    required this.cityBreakdown,
  });

  @override
  Widget build(BuildContext context) {
    final unavailable =
        totalProperties - availableProperties;
    final availablePercent = totalProperties > 0
        ? (availableProperties / totalProperties * 100)
            .toStringAsFixed(0)
        : '0';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Availability summary
          const _SectionHeader(
              title: 'Availability Summary',
              icon: Icons.home_outlined),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _KpiCard(
                  title: 'Available',
                  value: '$availableProperties',
                  icon: Icons.check_circle_outline,
                  color: Colors.green,
                  subtitle: '$availablePercent% of total',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _KpiCard(
                  title: 'Unavailable',
                  value: '$unavailable',
                  icon: Icons.cancel_outlined,
                  color: Colors.red,
                  subtitle:
                      '${(100 - int.parse(availablePercent))}% of total',
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          if (totalProperties > 0)
            _ProgressCard(
              title: 'Available Properties',
              value: availableProperties / totalProperties,
              label: '$availablePercent%',
              color: Colors.green,
            ),

          const SizedBox(height: 24),

          // Property type breakdown
          if (typeBreakdown.isNotEmpty) ...[
            const _SectionHeader(
                title: 'Properties by Type',
                icon: Icons.category_outlined),
            const SizedBox(height: 12),
            _HorizontalBarChart(
              data: typeBreakdown,
              total: totalProperties,
              colorList: [
                Colors.deepPurple,
                Colors.blue,
                Colors.teal,
                Colors.green,
                Colors.orange,
                Colors.red,
              ],
            ),
          ],

          const SizedBox(height: 24),

          // City breakdown
          if (cityBreakdown.isNotEmpty) ...[
            const _SectionHeader(
                title: 'Top Cities by Listings',
                icon: Icons.location_city_outlined),
            const SizedBox(height: 12),
            _HorizontalBarChart(
              data: cityBreakdown,
              total: totalProperties,
              colorList: [
                Colors.indigo,
                Colors.purple,
                Colors.cyan,
                Colors.teal,
                Colors.amber,
                Colors.orange,
              ],
            ),
          ],

          const SizedBox(height: 30),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════
//  BAR CHART (Monthly Trend)
// ══════════════════════════════════════════
class _BarChart extends StatelessWidget {
  final Map<String, int> data;
  final Color color;
  final String valuePrefix;
  final bool formatShort;

  const _BarChart({
    required this.data,
    required this.color,
    this.valuePrefix = '',
    this.formatShort = false,
  });

  @override
  Widget build(BuildContext context) {
    if (data.isEmpty) return const SizedBox.shrink();

    final maxVal =
        data.values.reduce((a, b) => a > b ? a : b);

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
        children: [
          // Bars
          SizedBox(
            height: 180,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: data.entries.map((entry) {
                final barHeight = maxVal > 0
                    ? (entry.value / maxVal) * 150
                    : 0.0;
                return Expanded(
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 3),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        // Value label
                        Text(
                          formatShort
                              ? _short(entry.value)
                              : '${entry.value}',
                          style: TextStyle(
                            fontSize: 9,
                            color: color,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 3),
                        // Bar
                        AnimatedContainer(
                          duration:
                              const Duration(milliseconds: 600),
                          height: barHeight.toDouble(),
                          decoration: BoxDecoration(
                            color: color,
                            borderRadius:
                                const BorderRadius.only(
                              topLeft: Radius.circular(4),
                              topRight: Radius.circular(4),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),

          const SizedBox(height: 8),
          const Divider(height: 1),
          const SizedBox(height: 8),

          // Month labels
          Row(
            children: data.entries.map((entry) {
              return Expanded(
                child: Text(
                  entry.key.split(' ').first, // Just month
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 10, color: Colors.grey),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  String _short(int val) {
    if (val >= 100000) return '${(val / 100000).toStringAsFixed(0)}L';
    if (val >= 1000) return '${(val / 1000).toStringAsFixed(0)}k';
    return '$val';
  }
}

// ══════════════════════════════════════════
//  HORIZONTAL BAR CHART (Type/City)
// ══════════════════════════════════════════
class _HorizontalBarChart extends StatelessWidget {
  final Map<String, int> data;
  final int total;
  final List<Color> colorList;

  const _HorizontalBarChart({
    required this.data,
    required this.total,
    required this.colorList,
  });

  @override
  Widget build(BuildContext context) {
    // Sort by value descending
    final sorted = data.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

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
        children: sorted.asMap().entries.map((entry) {
          final index = entry.key;
          final item = entry.value;
          final color =
              colorList[index % colorList.length];
          final percent = total > 0
              ? (item.value / total * 100)
              : 0.0;

          return Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment:
                      MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          item.key,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Text(
                          '${item.value}',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: color,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '(${percent.toStringAsFixed(0)}%)',
                          style: const TextStyle(
                              fontSize: 11,
                              color: Colors.grey),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                // Progress bar
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: total > 0
                        ? item.value / total
                        : 0,
                    backgroundColor:
                        color.withOpacity(0.1),
                    valueColor:
                        AlwaysStoppedAnimation<Color>(color),
                    minHeight: 8,
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}

// ══════════════════════════════════════════
//  REUSABLE WIDGETS
// ══════════════════════════════════════════

class _KpiCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final String subtitle;
  final bool wide;
  final bool large;

  const _KpiCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    required this.subtitle,
    this.wide = false,
    this.large = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: wide ? double.infinity : null,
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
      child: wide
          ? Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: color, size: 28),
                ),
                const SizedBox(width: 16),
                Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 12)),
                    Text(value,
                        style: TextStyle(
                          fontSize: large ? 26 : 20,
                          fontWeight: FontWeight.bold,
                          color: color,
                        )),
                    Text(subtitle,
                        style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 11)),
                  ],
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: color, size: 22),
                ),
                const SizedBox(height: 10),
                Text(value,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: color,
                    )),
                Text(title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13)),
                Text(subtitle,
                    style: const TextStyle(
                        color: Colors.grey, fontSize: 11)),
              ],
            ),
    );
  }
}

class _StatusCountCard extends StatelessWidget {
  final String label;
  final int count;
  final int total;
  final Color color;
  final IconData icon;

  const _StatusCountCard({
    required this.label,
    required this.count,
    required this.total,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final percent =
        total > 0 ? (count / total * 100).toStringAsFixed(0) : '0';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(0.2)),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.shade200,
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: const TextStyle(
                      color: Colors.grey, fontSize: 11)),
              Text('$count',
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: color)),
              Text('$percent% of total',
                  style: const TextStyle(
                      fontSize: 10, color: Colors.grey)),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProgressCard extends StatelessWidget {
  final String title;
  final double value;
  final String label;
  final Color color;

  const _ProgressCard({
    required this.title,
    required this.value,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.shade200,
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title,
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600)),
              Text(label,
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: color)),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: value.clamp(0.0, 1.0),
              backgroundColor: color.withOpacity(0.1),
              valueColor: AlwaysStoppedAnimation<Color>(color),
              minHeight: 10,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final IconData icon;

  const _SectionHeader({
    required this.title,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 18,
          decoration: BoxDecoration(
            color: Colors.deepPurple,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Icon(icon, color: Colors.deepPurple, size: 18),
        const SizedBox(width: 6),
        Text(
          title,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
      ],
    );
  }
}