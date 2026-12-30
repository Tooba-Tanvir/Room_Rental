// admin_reviews_screen.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AdminReviewsScreen extends StatefulWidget {
  const AdminReviewsScreen({Key? key}) : super(key: key);

  @override
  State<AdminReviewsScreen> createState() =>
      _AdminReviewsScreenState();
}

class _AdminReviewsScreenState extends State<AdminReviewsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  final TextEditingController _searchController =
      TextEditingController();
  String _searchQuery = '';
  int _filterRating = 0;
  String _sortBy = 'newest';

  // Stats
  int _totalReviews = 0;
  double _avgRating = 0.0;
  int _fiveStars = 0;
  int _fourStars = 0;
  int _threeStars = 0;
  int _twoStars = 0;
  int _oneStar = 0;
  int _flaggedReviews = 0;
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

  // ✅ Load review stats from Firestore
  Future<void> _loadStats() async {
    setState(() => _isLoadingStats = true);
    try {
      final snap = await FirebaseFirestore.instance
          .collection('reviews')
          .get();

      double totalRating = 0;
      int five = 0, four = 0, three = 0, two = 0, one = 0, flagged = 0;

      for (var doc in snap.docs) {
        // ✅ Null-safe
        final data = doc.data() as Map<String, dynamic>? ?? {};
        final rating =
            double.tryParse(data['rating']?.toString() ?? '0') ?? 0;
        totalRating += rating;
        final r = rating.round();
        if (r == 5) five++;
        else if (r == 4) four++;
        else if (r == 3) three++;
        else if (r == 2) two++;
        else if (r == 1) one++;
        if (data['isFlagged'] == true) flagged++;
      }

      if (mounted) {
        setState(() {
          _totalReviews = snap.docs.length;
          _avgRating = snap.docs.isNotEmpty
              ? totalRating / snap.docs.length
              : 0.0;
          _fiveStars = five;
          _fourStars = four;
          _threeStars = three;
          _twoStars = two;
          _oneStar = one;
          _flaggedReviews = flagged;
          _isLoadingStats = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingStats = false);
    }
  }

  // ✅ Build Firestore query
  Query _buildQuery(String tabFilter) {
    Query query = FirebaseFirestore.instance.collection('reviews');
    if (tabFilter == 'flagged') {
      query = query.where('isFlagged', isEqualTo: true);
    }
    if (_filterRating > 0) {
      query = query.where('rating', isEqualTo: _filterRating.toDouble());
    }
    switch (_sortBy) {
      case 'rating_high':
        return query.orderBy('rating', descending: true);
      case 'rating_low':
        return query.orderBy('rating', descending: false);
      case 'oldest':
        return query.orderBy('createdAt', descending: false);
      default:
        return query.orderBy('createdAt', descending: true);
    }
  }

  // ✅ Delete review with confirmation
  Future<void> _deleteReview(
      BuildContext context, String reviewId, String title) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.delete_outline, color: Colors.red),
            SizedBox(width: 8),
            Text('Delete Review',
                style: TextStyle(color: Colors.red)),
          ],
        ),
        content: Text('Delete review for "$title"?\n\nThis cannot be undone.',
            style: const TextStyle(height: 1.5)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8))),
            child: const Text('Delete',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await FirebaseFirestore.instance
          .collection('reviews')
          .doc(reviewId)
          .delete();
      _loadStats();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Review deleted.'),
              backgroundColor: Colors.red),
        );
      }
    }
  }

  // ✅ Toggle flag
  Future<void> _toggleFlag(String reviewId, bool isFlagged) async {
    await FirebaseFirestore.instance
        .collection('reviews')
        .doc(reviewId)
        .update({'isFlagged': !isFlagged});
    _loadStats();
  }

  void _showSortSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) {
        final options = [
          {'key': 'newest', 'label': 'Newest First', 'icon': Icons.access_time},
          {'key': 'oldest', 'label': 'Oldest First', 'icon': Icons.history},
          {'key': 'rating_high', 'label': 'Rating: High to Low', 'icon': Icons.star},
          {'key': 'rating_low', 'label': 'Rating: Low to High', 'icon': Icons.star_outline},
        ];
        return Container(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 40, height: 4,
                  decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 16),
              const Align(
                alignment: Alignment.centerLeft,
                child: Text('Sort By',
                    style: TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold)),
              ),
              const SizedBox(height: 12),
              ...options.map((opt) => ListTile(
                    leading: Icon(opt['icon'] as IconData,
                        color: _sortBy == opt['key']
                            ? Colors.deepPurple
                            : Colors.grey),
                    title: Text(opt['label'] as String,
                        style: TextStyle(
                            fontWeight: _sortBy == opt['key']
                                ? FontWeight.bold
                                : FontWeight.normal,
                            color: _sortBy == opt['key']
                                ? Colors.deepPurple
                                : Colors.black87)),
                    trailing: _sortBy == opt['key']
                        ? const Icon(Icons.check_circle,
                            color: Colors.deepPurple)
                        : null,
                    onTap: () {
                      setState(() => _sortBy = opt['key'] as String);
                      Navigator.pop(context);
                    },
                  )),
              const SizedBox(height: 10),
            ],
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
        title: const Text('Reviews Management',
            style: TextStyle(
                color: Colors.white, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.deepPurple,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
        actions: [
          IconButton(
              onPressed: _showSortSheet,
              icon: const Icon(Icons.sort, color: Colors.white)),
          IconButton(
              onPressed: _loadStats,
              icon: const Icon(Icons.refresh, color: Colors.white)),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          labelStyle: const TextStyle(
              fontWeight: FontWeight.bold, fontSize: 13),
          tabs: [
            const Tab(text: 'All Reviews'),
            Tab(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Flagged'),
                  if (_flaggedReviews > 0) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(10)),
                      child: Text('$_flaggedReviews',
                          style: const TextStyle(
                              fontSize: 10,
                              color: Colors.white,
                              fontWeight: FontWeight.bold)),
                    ),
                  ],
                ],
              ),
            ),
            const Tab(text: 'Stats'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildReviewsTab('all'),
          _buildReviewsTab('flagged'),
          _buildStatsTab(),
        ],
      ),
    );
  }

  // ══════════════════════════════════════════
  //  REVIEWS LIST TAB
  // ══════════════════════════════════════════
  Widget _buildReviewsTab(String tabFilter) {
    return Column(
      children: [
        // Search + Rating filter
        Container(
          color: Colors.white,
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Container(
                decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(12)),
                child: TextField(
                  controller: _searchController,
                  onChanged: (val) =>
                      setState(() => _searchQuery = val.toLowerCase()),
                  decoration: InputDecoration(
                    hintText: 'Search by property, tenant or review...',
                    hintStyle:
                        const TextStyle(fontSize: 13, color: Colors.grey),
                    prefixIcon: const Icon(Icons.search,
                        color: Colors.deepPurple),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear,
                                color: Colors.grey, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            })
                        : null,
                    border: InputBorder.none,
                    contentPadding:
                        const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 34,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _RatingChip(
                        label: 'All',
                        isSelected: _filterRating == 0,
                        onTap: () =>
                            setState(() => _filterRating = 0)),
                    ...List.generate(5, (i) {
                      final star = 5 - i;
                      return _RatingChip(
                        label: '$star ★',
                        isSelected: _filterRating == star,
                        color: _starColor(star),
                        onTap: () =>
                            setState(() => _filterRating = star),
                      );
                    }),
                  ],
                ),
              ),
            ],
          ),
        ),

        // List
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: _buildQuery(tabFilter).snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                    child: CircularProgressIndicator(
                        color: Colors.deepPurple));
              }
              if (snapshot.hasError) {
                return Center(
                    child: Text('Error: ${snapshot.error}'));
              }
              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return _buildEmpty(tabFilter);
              }

              final docs = snapshot.data!.docs.where((doc) {
                if (_searchQuery.isEmpty) return true;
                // ✅ Null-safe
                final data =
                    doc.data() as Map<String, dynamic>? ?? {};
                return (data['propertyTitle'] ?? '')
                        .toString()
                        .toLowerCase()
                        .contains(_searchQuery) ||
                    (data['tenantName'] ?? '')
                        .toString()
                        .toLowerCase()
                        .contains(_searchQuery) ||
                    (data['review'] ?? '')
                        .toString()
                        .toLowerCase()
                        .contains(_searchQuery);
              }).toList();

              if (docs.isEmpty) {
                return _buildEmpty(tabFilter, isSearch: true);
              }

              return ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: docs.length,
                itemBuilder: (context, index) {
                  // ✅ Null-safe
                  final data =
                      docs[index].data() as Map<String, dynamic>? ?? {};
                  final reviewId = docs[index].id;
                  return _AdminReviewCard(
                    data: data,
                    reviewId: reviewId,
                    onDelete: () => _deleteReview(context, reviewId,
                        data['propertyTitle'] ?? 'Property'),
                    onToggleFlag: () => _toggleFlag(
                        reviewId, data['isFlagged'] as bool? ?? false),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  // ══════════════════════════════════════════
  //  STATS TAB
  // ══════════════════════════════════════════
  Widget _buildStatsTab() {
    if (_isLoadingStats) {
      return const Center(
          child: CircularProgressIndicator(color: Colors.deepPurple));
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top 3 KPI boxes
          Row(
            children: [
              Expanded(
                child: _StatBox(
                  value: '$_totalReviews',
                  label: 'Total Reviews',
                  icon: Icons.rate_review_outlined,
                  color: Colors.deepPurple,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatBox(
                  value: _avgRating.toStringAsFixed(1),
                  label: 'Avg Rating',
                  icon: Icons.star_rounded,
                  color: Colors.amber,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatBox(
                  value: '$_flaggedReviews',
                  label: 'Flagged',
                  icon: Icons.flag_outlined,
                  color: Colors.red,
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          // Big rating card with breakdown bars
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                    color: Colors.grey.shade200,
                    blurRadius: 6,
                    offset: const Offset(0, 3))
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Big number + stars
                Column(
                  children: [
                    Text(
                      _avgRating.toStringAsFixed(1),
                      style: const TextStyle(
                          fontSize: 52,
                          fontWeight: FontWeight.bold,
                          color: Colors.deepPurple),
                    ),
                    Row(
                      children: List.generate(
                          5,
                          (i) => Icon(
                                i < _avgRating.round()
                                    ? Icons.star_rounded
                                    : Icons.star_outline_rounded,
                                color: Colors.amber,
                                size: 20,
                              )),
                    ),
                    const SizedBox(height: 4),
                    Text('$_totalReviews reviews',
                        style: const TextStyle(
                            color: Colors.grey, fontSize: 12)),
                  ],
                ),
                const SizedBox(width: 24),
                // Breakdown bars
                Expanded(
                  child: Column(
                    children: [
                      _RatingBar(star: 5, count: _fiveStars, total: _totalReviews, color: Colors.green),
                      _RatingBar(star: 4, count: _fourStars, total: _totalReviews, color: Colors.lightGreen),
                      _RatingBar(star: 3, count: _threeStars, total: _totalReviews, color: Colors.amber),
                      _RatingBar(star: 2, count: _twoStars, total: _totalReviews, color: Colors.orange),
                      _RatingBar(star: 1, count: _oneStar, total: _totalReviews, color: Colors.red),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Distribution bar chart
          const Text('Rating Distribution',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                    color: Colors.grey.shade200,
                    blurRadius: 6,
                    offset: const Offset(0, 3))
              ],
            ),
            child: SizedBox(
              height: 170,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _DistBar(label: '1★', count: _oneStar, max: _totalReviews, color: Colors.red),
                  _DistBar(label: '2★', count: _twoStars, max: _totalReviews, color: Colors.orange),
                  _DistBar(label: '3★', count: _threeStars, max: _totalReviews, color: Colors.amber),
                  _DistBar(label: '4★', count: _fourStars, max: _totalReviews, color: Colors.lightGreen),
                  _DistBar(label: '5★', count: _fiveStars, max: _totalReviews, color: Colors.green),
                ],
              ),
            ),
          ),

          const SizedBox(height: 30),
        ],
      ),
    );
  }

  Widget _buildEmpty(String tabFilter, {bool isSearch = false}) {
    String msg = isSearch
        ? 'No reviews match your search.'
        : tabFilter == 'flagged'
            ? 'No flagged reviews.'
            : 'No reviews found.';
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.star_outline, size: 70, color: Colors.grey.shade300),
          const SizedBox(height: 16),
          Text(msg,
              style: const TextStyle(
                  color: Colors.grey,
                  fontSize: 15,
                  fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }

  Color _starColor(int star) {
    switch (star) {
      case 5: return Colors.green;
      case 4: return Colors.lightGreen;
      case 3: return Colors.amber;
      case 2: return Colors.orange;
      default: return Colors.red;
    }
  }
}

// ══════════════════════════════════════════
//  ADMIN REVIEW CARD
// ══════════════════════════════════════════
class _AdminReviewCard extends StatelessWidget {
  final Map<String, dynamic> data;
  final String reviewId;
  final VoidCallback onDelete;
  final VoidCallback onToggleFlag;

  const _AdminReviewCard({
    required this.data,
    required this.reviewId,
    required this.onDelete,
    required this.onToggleFlag,
  });

  @override
  Widget build(BuildContext context) {
    final rating =
        double.tryParse(data['rating']?.toString() ?? '0') ?? 0;
    final isFlagged = data['isFlagged'] as bool? ?? false;
    final propertyTitle = data['propertyTitle'] ?? 'Property';
    final tenantName = data['tenantName'] ?? 'Tenant';
    final reviewText = data['review'] ?? '';
    final propertyCity = data['propertyCity'] ?? '';
    final createdAt = data['createdAt'];

    String dateStr = '';
    if (createdAt is Timestamp) {
      final dt = createdAt.toDate();
      dateStr = '${dt.day}/${dt.month}/${dt.year}';
    }

    Color ratingColor = rating >= 4
        ? Colors.green
        : rating >= 3
            ? Colors.amber
            : Colors.red;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isFlagged ? Colors.red.shade200 : Colors.grey.shade200,
          width: isFlagged ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
              color: Colors.grey.shade200,
              blurRadius: 6,
              offset: const Offset(0, 3))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 10),
            decoration: BoxDecoration(
              color: isFlagged ? Colors.red.shade50 : Colors.grey.shade50,
              borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16),
                  topRight: Radius.circular(16)),
            ),
            child: Row(
              children: [
                // Rating badge
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                      color: ratingColor,
                      borderRadius: BorderRadius.circular(20)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.star_rounded,
                          color: Colors.white, size: 13),
                      const SizedBox(width: 3),
                      Text(rating.toStringAsFixed(1),
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Row(
                  children: List.generate(
                      5,
                      (i) => Icon(
                            i < rating.round()
                                ? Icons.star_rounded
                                : Icons.star_outline_rounded,
                            color: Colors.amber,
                            size: 16,
                          )),
                ),
                const Spacer(),
                if (isFlagged)
                  Container(
                    margin: const EdgeInsets.only(right: 6),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                        color: Colors.red,
                        borderRadius: BorderRadius.circular(10)),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.flag,
                            color: Colors.white, size: 11),
                        SizedBox(width: 3),
                        Text('Flagged',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                // Flag button
                GestureDetector(
                  onTap: onToggleFlag,
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                        color: (isFlagged ? Colors.red : Colors.grey)
                            .withOpacity(0.1),
                        shape: BoxShape.circle),
                    child: Icon(
                        isFlagged ? Icons.flag : Icons.flag_outlined,
                        color:
                            isFlagged ? Colors.red : Colors.grey,
                        size: 17),
                  ),
                ),
                const SizedBox(width: 6),
                // Delete button
                GestureDetector(
                  onTap: onDelete,
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                        color: Colors.red.withOpacity(0.1),
                        shape: BoxShape.circle),
                    child: const Icon(Icons.delete_outline,
                        color: Colors.red, size: 17),
                  ),
                ),
              ],
            ),
          ),

          // Body
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.home_outlined,
                        size: 14, color: Colors.deepPurple),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(propertyTitle,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                    ),
                  ],
                ),
                if (propertyCity.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Row(
                      children: [
                        const Icon(Icons.location_on_outlined,
                            size: 12, color: Colors.grey),
                        const SizedBox(width: 3),
                        Text(propertyCity,
                            style: const TextStyle(
                                fontSize: 11, color: Colors.grey)),
                      ],
                    ),
                  ),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Text(
                    reviewText.isEmpty ? 'No review text.' : reviewText,
                    style: const TextStyle(
                        fontSize: 13,
                        color: Colors.black87,
                        height: 1.5),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.person_outline,
                            size: 13, color: Colors.grey),
                        const SizedBox(width: 4),
                        Text(tenantName,
                            style: const TextStyle(
                                fontSize: 12,
                                color: Colors.grey,
                                fontWeight: FontWeight.w500)),
                      ],
                    ),
                    Text(
                      dateStr.isNotEmpty ? 'Posted $dateStr' : '',
                      style: const TextStyle(
                          fontSize: 11, color: Colors.grey),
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
}

// ══════════════════════════════════════════
//  REUSABLE WIDGETS
// ══════════════════════════════════════════
class _RatingBar extends StatelessWidget {
  final int star, count, total;
  final Color color;
  const _RatingBar(
      {required this.star,
      required this.count,
      required this.total,
      required this.color});

  @override
  Widget build(BuildContext context) {
    final percent = total > 0 ? count / total : 0.0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Text('$star',
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey)),
          const SizedBox(width: 3),
          const Icon(Icons.star_rounded,
              size: 12, color: Colors.amber),
          const SizedBox(width: 8),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: percent,
                backgroundColor: Colors.grey.shade200,
                valueColor: AlwaysStoppedAnimation<Color>(color),
                minHeight: 8,
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 26,
            child: Text('$count',
                style: const TextStyle(
                    fontSize: 11, color: Colors.grey),
                textAlign: TextAlign.right),
          ),
        ],
      ),
    );
  }
}

class _DistBar extends StatelessWidget {
  final String label;
  final int count, max;
  final Color color;
  const _DistBar(
      {required this.label,
      required this.count,
      required this.max,
      required this.color});

  @override
  Widget build(BuildContext context) {
    final h = max > 0 ? (count / max) * 120 : 0.0;
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Text('$count',
            style: TextStyle(
                fontSize: 11,
                color: color,
                fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Container(
          width: 46,
          height: h,
          decoration: BoxDecoration(
            color: color,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(6),
              topRight: Radius.circular(6),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(label,
            style: const TextStyle(fontSize: 11, color: Colors.grey)),
      ],
    );
  }
}

class _StatBox extends StatelessWidget {
  final String value, label;
  final IconData icon;
  final Color color;
  const _StatBox(
      {required this.value,
      required this.label,
      required this.icon,
      required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
              color: Colors.grey.shade200,
              blurRadius: 5,
              offset: const Offset(0, 2))
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                shape: BoxShape.circle),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(height: 6),
          Text(value,
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: color)),
          Text(label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 10, color: Colors.grey)),
        ],
      ),
    );
  }
}

class _RatingChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  final Color color;
  const _RatingChip(
      {required this.label,
      required this.isSelected,
      required this.onTap,
      this.color = Colors.deepPurple});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        padding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? color : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: isSelected ? color : Colors.grey.shade300),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isSelected
                    ? Colors.white
                    : Colors.grey.shade700)),
      ),
    );
  }
}