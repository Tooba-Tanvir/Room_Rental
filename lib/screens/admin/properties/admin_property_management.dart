import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

// ══════════════════════════════════════════
//  ADMIN PROPERTY MANAGEMENT SCREEN
// ══════════════════════════════════════════
class AdminPropertyManagementScreen extends StatefulWidget {
  const AdminPropertyManagementScreen({Key? key}) : super(key: key);

  @override
  State<AdminPropertyManagementScreen> createState() =>
      _AdminPropertyManagementScreenState();
}

class _AdminPropertyManagementScreenState
    extends State<AdminPropertyManagementScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // ── Search & Filter ──
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedType = 'All';
  String _selectedCity = 'All';
  String _sortBy = 'newest';

  // ── Stats from Firestore ──
  int _totalProperties = 0;
  int _availableProperties = 0;
  int _unavailableProperties = 0;
  int _featuredProperties = 0;
  bool _isLoadingStats = true;

  // ── All cities from DB ──
  List<String> _cities = ['All'];

  final List<String> _propertyTypes = [
    'All',
    'House',
    'Apartment',
    'Room',
    'Shop',
    'Office',
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadStats();
    _loadCities();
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
      final allSnap = await FirebaseFirestore.instance
          .collection('properties')
          .get();

      int available = 0;
      int unavailable = 0;
      int featured = 0;

      for (var doc in allSnap.docs) {
        final data = doc.data() as Map<String, dynamic>? ?? {};
        if (data['isAvailable'] == true) {
          available++;
        } else {
          unavailable++;
        }
        if (data['isFeatured'] == true) featured++;
      }

      if (mounted) {
        setState(() {
          _totalProperties = allSnap.docs.length;
          _availableProperties = available;
          _unavailableProperties = unavailable;
          _featuredProperties = featured;
          _isLoadingStats = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingStats = false);
    }
  }

  // ✅ Load all distinct cities from Firestore
  Future<void> _loadCities() async {
    try {
      final snap = await FirebaseFirestore.instance
          .collection('properties')
          .get();

      final Set<String> citySet = {'All'};
      for (var doc in snap.docs) {
        final data = doc.data() as Map<String, dynamic>? ?? {};
        final city = data['city']?.toString() ?? '';
        if (city.isNotEmpty) citySet.add(city);
      }

      if (mounted) {
        setState(() {
          _cities = citySet.toList()..sort();
        });
      }
    } catch (_) {}
  }

  // ✅ Build Firestore query based on tab + filters
  Query _buildQuery(String statusFilter) {
    Query query = FirebaseFirestore.instance.collection('properties');

    if (statusFilter == 'available') {
      query = query.where('isAvailable', isEqualTo: true);
    } else if (statusFilter == 'unavailable') {
      query = query.where('isAvailable', isEqualTo: false);
    }

    if (_selectedType != 'All') {
      query = query.where('type', isEqualTo: _selectedType);
    }

    if (_selectedCity != 'All') {
      query = query.where('city', isEqualTo: _selectedCity);
    }

    switch (_sortBy) {
      case 'price_low':
        query = query.orderBy('price', descending: false);
        break;
      case 'price_high':
        query = query.orderBy('price', descending: true);
        break;
      case 'oldest':
        query = query.orderBy('createdAt', descending: false);
        break;
      case 'newest':
      default:
        query = query.orderBy('createdAt', descending: true);
    }

    return query;
  }

  // ✅ Delete property with confirm dialog
  Future<void> _deleteProperty(
    BuildContext context,
    String docId,
    String title,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.red),
            SizedBox(width: 8),
            Text('Delete Property', style: TextStyle(color: Colors.red)),
          ],
        ),
        content: Text(
          'Delete "$title"?\n\nThis cannot be undone.',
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
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await FirebaseFirestore.instance
          .collection('properties')
          .doc(docId)
          .delete();
      _loadStats();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('"$title" deleted.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // ✅ Toggle availability
  Future<void> _toggleAvailability(String docId, bool current) async {
    await FirebaseFirestore.instance.collection('properties').doc(docId).update(
      {'isAvailable': !current},
    );
    _loadStats();
  }

  // ✅ Toggle featured
  Future<void> _toggleFeatured(String docId, bool current) async {
    await FirebaseFirestore.instance.collection('properties').doc(docId).update(
      {'isFeatured': !current},
    );
    _loadStats();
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
          {'key': 'newest', 'label': 'Newest First', 'icon': Icons.access_time},
          {'key': 'oldest', 'label': 'Oldest First', 'icon': Icons.history},
          {
            'key': 'price_low',
            'label': 'Price: Low to High',
            'icon': Icons.arrow_upward,
          },
          {
            'key': 'price_high',
            'label': 'Price: High to Low',
            'icon': Icons.arrow_downward,
          },
        ];
        return Container(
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
              const SizedBox(height: 12),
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
                      ? const Icon(Icons.check_circle, color: Colors.deepPurple)
                      : null,
                  onTap: () {
                    setState(() => _sortBy = opt['key'] as String);
                    Navigator.pop(context);
                  },
                ),
              ),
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
        title: const Text(
          'Property Management',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.deepPurple,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
        actions: [
          IconButton(
            onPressed: _showSortSheet,
            icon: const Icon(Icons.sort, color: Colors.white),
            tooltip: 'Sort',
          ),
          IconButton(
            onPressed: () {
              _loadStats();
              _loadCities();
            },
            icon: const Icon(Icons.refresh, color: Colors.white),
            tooltip: 'Refresh',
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
            Tab(text: 'All'),
            Tab(text: 'Available'),
            Tab(text: 'Unavailable'),
          ],
        ),
      ),
      body: Column(
        children: [
          // ── STATS BANNER ──
          _isLoadingStats
              ? Container(
                  height: 90,
                  color: Colors.deepPurple,
                  child: const Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  ),
                )
              : Container(
                  color: Colors.deepPurple,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Row(
                    children: [
                      _StatBadge(
                        label: 'Total',
                        value: '$_totalProperties',
                        color: Colors.white,
                        bgColor: Colors.white24,
                      ),
                      const SizedBox(width: 8),
                      _StatBadge(
                        label: 'Available',
                        value: '$_availableProperties',
                        color: Colors.white,
                        bgColor: Colors.green.withOpacity(0.3),
                      ),
                      const SizedBox(width: 8),
                      _StatBadge(
                        label: 'Unavailable',
                        value: '$_unavailableProperties',
                        color: Colors.white,
                        bgColor: Colors.red.withOpacity(0.3),
                      ),
                      const SizedBox(width: 8),
                      _StatBadge(
                        label: 'Featured',
                        value: '$_featuredProperties',
                        color: Colors.white,
                        bgColor: Colors.amber.withOpacity(0.3),
                      ),
                    ],
                  ),
                ),

          // ── SEARCH + FILTERS ──
          Container(
            color: Colors.white,
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                // Search bar
                Container(
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: TextField(
                    controller: _searchController,
                    onChanged: (val) =>
                        setState(() => _searchQuery = val.toLowerCase()),
                    decoration: InputDecoration(
                      hintText: 'Search by title, city, area...',
                      hintStyle: const TextStyle(
                        fontSize: 13,
                        color: Colors.grey,
                      ),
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
                const SizedBox(height: 10),

                // Type + City filters
                Row(
                  children: [
                    // Type dropdown
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _selectedType,
                            isExpanded: true,
                            icon: const Icon(
                              Icons.keyboard_arrow_down,
                              color: Colors.deepPurple,
                              size: 20,
                            ),
                            style: const TextStyle(
                              fontSize: 13,
                              color: Colors.black87,
                            ),
                            items: _propertyTypes
                                .map(
                                  (t) => DropdownMenuItem(
                                    value: t,
                                    child: Text(t),
                                  ),
                                )
                                .toList(),
                            onChanged: (val) =>
                                setState(() => _selectedType = val ?? 'All'),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    // City dropdown
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _cities.contains(_selectedCity)
                                ? _selectedCity
                                : 'All',
                            isExpanded: true,
                            icon: const Icon(
                              Icons.keyboard_arrow_down,
                              color: Colors.deepPurple,
                              size: 20,
                            ),
                            style: const TextStyle(
                              fontSize: 13,
                              color: Colors.black87,
                            ),
                            items: _cities
                                .map(
                                  (c) => DropdownMenuItem(
                                    value: c,
                                    child: Text(c),
                                  ),
                                )
                                .toList(),
                            onChanged: (val) =>
                                setState(() => _selectedCity = val ?? 'All'),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // ── PROPERTY LIST TABS ──
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _PropertyList(
                  query: _buildQuery('all'),
                  searchQuery: _searchQuery,
                  onDelete: (id, title) => _deleteProperty(context, id, title),
                  onToggleAvailability: _toggleAvailability,
                  onToggleFeatured: _toggleFeatured,
                ),
                _PropertyList(
                  query: _buildQuery('available'),
                  searchQuery: _searchQuery,
                  onDelete: (id, title) => _deleteProperty(context, id, title),
                  onToggleAvailability: _toggleAvailability,
                  onToggleFeatured: _toggleFeatured,
                ),
                _PropertyList(
                  query: _buildQuery('unavailable'),
                  searchQuery: _searchQuery,
                  onDelete: (id, title) => _deleteProperty(context, id, title),
                  onToggleAvailability: _toggleAvailability,
                  onToggleFeatured: _toggleFeatured,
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
//  PROPERTY LIST — STREAM BUILDER
// ══════════════════════════════════════════
class _PropertyList extends StatelessWidget {
  final Query query;
  final String searchQuery;
  final void Function(String id, String title) onDelete;
  final void Function(String id, bool current) onToggleAvailability;
  final void Function(String id, bool current) onToggleFeatured;

  const _PropertyList({
    required this.query,
    required this.searchQuery,
    required this.onDelete,
    required this.onToggleAvailability,
    required this.onToggleFeatured,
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
                const Icon(Icons.error_outline, color: Colors.red, size: 50),
                const SizedBox(height: 12),
                Text(
                  'Error: ${snapshot.error}',
                  style: const TextStyle(color: Colors.grey),
                ),
              ],
            ),
          );
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return _buildEmpty();
        }

        // Apply local search filter
        final docs = snapshot.data!.docs.where((doc) {
          if (searchQuery.isEmpty) return true;
          final data = doc.data() as Map<String, dynamic>? ?? {};
          final title = (data['title'] ?? '').toString().toLowerCase();
          final city = (data['city'] ?? '').toString().toLowerCase();
          final area = (data['area'] ?? '').toString().toLowerCase();
          return title.contains(searchQuery) ||
              city.contains(searchQuery) ||
              area.contains(searchQuery);
        }).toList();

        if (docs.isEmpty) {
          return _buildEmpty(message: 'No properties match your search.');
        }

        return RefreshIndicator(
          color: Colors.deepPurple,
          onRefresh: () async => snapshot.data?.docs,
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final data = docs[index].data() as Map<String, dynamic>? ?? {};
              final docId = docs[index].id;
              return _AdminPropertyCard(
                data: data,
                docId: docId,
                onDelete: () => onDelete(docId, data['title'] ?? ''),
                onToggleAvailability: () => onToggleAvailability(
                  docId,
                  data['isAvailable'] as bool? ?? true,
                ),
                onToggleFeatured: () => onToggleFeatured(
                  docId,
                  data['isFeatured'] as bool? ?? false,
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildEmpty({String message = 'No properties found.'}) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.home_outlined, size: 70, color: Colors.grey.shade300),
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
//  ADMIN PROPERTY CARD
// ══════════════════════════════════════════
class _AdminPropertyCard extends StatelessWidget {
  final Map<String, dynamic> data;
  final String docId;
  final VoidCallback onDelete;
  final VoidCallback onToggleAvailability;
  final VoidCallback onToggleFeatured;

  const _AdminPropertyCard({
    required this.data,
    required this.docId,
    required this.onDelete,
    required this.onToggleAvailability,
    required this.onToggleFeatured,
  });

  @override
  Widget build(BuildContext context) {
    final images = List<String>.from(data['images'] ?? []);
    final imageUrl = images.isNotEmpty ? images[0] : '';
    final isAvailable = data['isAvailable'] as bool? ?? true;
    final isFeatured = data['isFeatured'] as bool? ?? false;
    final title = data['title'] ?? 'Property';
    final city = data['city'] ?? '';
    final area = data['area'] ?? '';
    final type = data['type'] ?? '';
    final price = data['price'] ?? '0';
    final bedrooms = data['bedrooms'] ?? 0;
    final bathrooms = data['bathrooms'] ?? 0;
    final landlordId = data['landlordId'] ?? '';

    return GestureDetector(
      // ✅ Navigates to detail screen defined below in this same file
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => AdminPropertyDetailScreen(propertyId: docId),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isFeatured ? Colors.amber.shade300 : Colors.grey.shade200,
            width: isFeatured ? 1.5 : 1,
          ),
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
            // ── Image with badges ──
            Stack(
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(16),
                    topRight: Radius.circular(16),
                  ),
                  child: imageUrl.isNotEmpty
                      ? Image.network(
                          imageUrl,
                          height: 170,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => _placeholder(),
                        )
                      : _placeholder(),
                ),

                // Availability badge
                Positioned(
                  top: 10,
                  left: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: isAvailable ? Colors.green : Colors.red,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      isAvailable ? 'Available' : 'Unavailable',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),

                // Featured badge
                if (isFeatured)
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.amber,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.star_rounded,
                            color: Colors.white,
                            size: 12,
                          ),
                          SizedBox(width: 3),
                          Text(
                            'Featured',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                // Type badge
                Positioned(
                  bottom: 10,
                  right: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.deepPurple,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      type,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),

            // ── Info section ──
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),

                  // Location
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        size: 13,
                        color: Colors.grey,
                      ),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          '$area, $city',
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
                  const SizedBox(height: 6),

                  // Landlord name from Firestore
                  FutureBuilder<DocumentSnapshot>(
                    future: FirebaseFirestore.instance
                        .collection('users')
                        .doc(landlordId)
                        .get(),
                    builder: (context, snap) {
                      final lData = snap.data?.data() as Map<String, dynamic>?;
                      final lName = lData?['name'] ?? 'Landlord';
                      return Row(
                        children: [
                          const Icon(
                            Icons.person_outline,
                            size: 13,
                            color: Colors.grey,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            lName,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 10),

                  // Price + features
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Rs. $price / mo',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: Colors.deepPurple,
                        ),
                      ),
                      Row(
                        children: [
                          _MiniChip(
                            icon: Icons.bed_outlined,
                            label: '$bedrooms',
                          ),
                          const SizedBox(width: 6),
                          _MiniChip(
                            icon: Icons.bathtub_outlined,
                            label: '$bathrooms',
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // ── Admin Action Buttons ──
                  Row(
                    children: [
                      Expanded(
                        child: _ActionButton(
                          label: isAvailable ? 'Unavailable' : 'Available',
                          icon: isAvailable
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          color: isAvailable ? Colors.orange : Colors.green,
                          onTap: onToggleAvailability,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _ActionButton(
                          label: isFeatured ? 'Unfeature' : 'Feature',
                          icon: isFeatured ? Icons.star : Icons.star_outline,
                          color: Colors.amber.shade700,
                          onTap: onToggleFeatured,
                        ),
                      ),
                      const SizedBox(width: 6),
                      _ActionButton(
                        label: 'Delete',
                        icon: Icons.delete_outline,
                        color: Colors.red,
                        onTap: onDelete,
                        compact: true,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _placeholder() {
    return Container(
      height: 170,
      width: double.infinity,
      color: Colors.deepPurple.shade50,
      child: const Icon(Icons.home, size: 60, color: Colors.deepPurple),
    );
  }
}

// ══════════════════════════════════════════
//  ADMIN PROPERTY DETAIL SCREEN
// ══════════════════════════════════════════
class AdminPropertyDetailScreen extends StatefulWidget {
  final String propertyId;

  const AdminPropertyDetailScreen({Key? key, required this.propertyId})
    : super(key: key);

  @override
  State<AdminPropertyDetailScreen> createState() =>
      _AdminPropertyDetailScreenState();
}

class _AdminPropertyDetailScreenState extends State<AdminPropertyDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  Map<String, dynamic> _propertyData = {};
  Map<String, dynamic> _landlordData = {};
  bool _isLoading = true;
  bool _isUpdating = false;

  int _totalBookings = 0;
  int _activeBookings = 0;
  int _totalReviews = 0;
  double _avgRating = 0.0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _loadPropertyData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // ✅ Load all property data + landlord info + stats
  Future<void> _loadPropertyData() async {
    setState(() => _isLoading = true);

    try {
      final propertyDoc = await FirebaseFirestore.instance
          .collection('properties')
          .doc(widget.propertyId)
          .get();

      if (!propertyDoc.exists) {
        if (mounted) {
          setState(() => _isLoading = false);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Property not found.'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      final propData = propertyDoc.data() as Map<String, dynamic>? ?? {};
      final landlordId = propData['landlordId'] ?? '';

      Map<String, dynamic> landlordData = {};
      if (landlordId.isNotEmpty) {
        final landlordDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(landlordId)
            .get();
        landlordData = landlordDoc.data() as Map<String, dynamic>? ?? {};
      }

      final allBookingsSnap = await FirebaseFirestore.instance
          .collection('bookings')
          .where('propertyId', isEqualTo: widget.propertyId)
          .get();

      final activeBookingsSnap = await FirebaseFirestore.instance
          .collection('bookings')
          .where('propertyId', isEqualTo: widget.propertyId)
          .where('status', isEqualTo: 'Accepted')
          .get();

      final reviewsSnap = await FirebaseFirestore.instance
          .collection('reviews')
          .where('propertyId', isEqualTo: widget.propertyId)
          .get();

      double totalRating = 0;
      for (var doc in reviewsSnap.docs) {
        final d = doc.data() as Map<String, dynamic>? ?? {};
        totalRating += double.tryParse(d['rating']?.toString() ?? '0') ?? 0;
      }
      final avgRating = reviewsSnap.docs.isNotEmpty
          ? totalRating / reviewsSnap.docs.length
          : 0.0;

      if (mounted) {
        setState(() {
          _propertyData = propData;
          _landlordData = landlordData;
          _totalBookings = allBookingsSnap.docs.length;
          _activeBookings = activeBookingsSnap.docs.length;
          _totalReviews = reviewsSnap.docs.length;
          _avgRating = avgRating;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to load property: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // ✅ Toggle availability
  Future<void> _toggleAvailability() async {
    final current = _propertyData['isAvailable'] as bool? ?? true;
    setState(() => _isUpdating = true);
    await FirebaseFirestore.instance
        .collection('properties')
        .doc(widget.propertyId)
        .update({'isAvailable': !current});
    setState(() {
      _propertyData['isAvailable'] = !current;
      _isUpdating = false;
    });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Property marked as ${!current ? 'Available' : 'Unavailable'}.',
          ),
          backgroundColor: !current ? Colors.green : Colors.orange,
        ),
      );
    }
  }

  // ✅ Toggle featured
  Future<void> _toggleFeatured() async {
    final current = _propertyData['isFeatured'] as bool? ?? false;
    setState(() => _isUpdating = true);
    await FirebaseFirestore.instance
        .collection('properties')
        .doc(widget.propertyId)
        .update({'isFeatured': !current});
    setState(() {
      _propertyData['isFeatured'] = !current;
      _isUpdating = false;
    });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            !current
                ? 'Property marked as Featured.'
                : 'Property removed from Featured.',
          ),
          backgroundColor: Colors.deepPurple,
        ),
      );
    }
  }

  // ✅ Delete property with confirmation
  Future<void> _deleteProperty() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.red),
            SizedBox(width: 8),
            Text('Delete Property', style: TextStyle(color: Colors.red)),
          ],
        ),
        content: Text(
          'Are you sure you want to delete "${_propertyData['title'] ?? 'this property'}"?\n\nThis cannot be undone.',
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
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await FirebaseFirestore.instance
          .collection('properties')
          .doc(widget.propertyId)
          .delete();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Property deleted successfully.'),
            backgroundColor: Colors.red,
          ),
        );
        Navigator.pop(context);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Colors.deepPurple),
            )
          : CustomScrollView(
              slivers: [
                // ── IMAGE SLIVER APP BAR ──
                SliverAppBar(
                  expandedHeight: 280,
                  pinned: true,
                  backgroundColor: Colors.deepPurple,
                  iconTheme: const IconThemeData(color: Colors.white),
                  actions: [
                    IconButton(
                      onPressed: _isUpdating ? null : _toggleFeatured,
                      icon: Icon(
                        (_propertyData['isFeatured'] ?? false)
                            ? Icons.star_rounded
                            : Icons.star_outline,
                        color: (_propertyData['isFeatured'] ?? false)
                            ? Colors.amber
                            : Colors.white,
                        size: 26,
                      ),
                      tooltip: 'Toggle Featured',
                    ),
                    IconButton(
                      onPressed: _deleteProperty,
                      icon: const Icon(
                        Icons.delete_outline,
                        color: Colors.white,
                      ),
                      tooltip: 'Delete Property',
                    ),
                  ],
                  flexibleSpace: FlexibleSpaceBar(
                    background: _buildImageGallery(),
                  ),
                ),

                SliverToBoxAdapter(
                  child: Column(
                    children: [
                      // ── TITLE + STATUS CARD ──
                      Container(
                        color: Colors.white,
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    _propertyData['title'] ?? 'Property',
                                    style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.deepPurple,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    _propertyData['type'] ?? '',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),

                            // Location
                            Row(
                              children: [
                                const Icon(
                                  Icons.location_on_outlined,
                                  color: Colors.deepPurple,
                                  size: 16,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '${_propertyData['area'] ?? ''}, ${_propertyData['city'] ?? ''}',
                                  style: const TextStyle(
                                    color: Colors.grey,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),

                            // Status chips
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _StatusChip(
                                  label: (_propertyData['isAvailable'] ?? true)
                                      ? 'Available'
                                      : 'Unavailable',
                                  color: (_propertyData['isAvailable'] ?? true)
                                      ? Colors.green
                                      : Colors.red,
                                  icon: (_propertyData['isAvailable'] ?? true)
                                      ? Icons.check_circle
                                      : Icons.cancel,
                                ),
                                if (_propertyData['isFeatured'] == true)
                                  const _StatusChip(
                                    label: 'Featured',
                                    color: Colors.amber,
                                    icon: Icons.star_rounded,
                                  ),
                                if (_propertyData['isFurnished'] == true)
                                  const _StatusChip(
                                    label: 'Furnished',
                                    color: Colors.teal,
                                    icon: Icons.chair_outlined,
                                  ),
                                if (_propertyData['hasParking'] == true)
                                  const _StatusChip(
                                    label: 'Parking',
                                    color: Colors.blue,
                                    icon: Icons.local_parking_outlined,
                                  ),
                              ],
                            ),
                            const SizedBox(height: 14),

                            // Price
                            Text(
                              'Rs. ${_propertyData['price'] ?? '0'} / month',
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                color: Colors.deepPurple,
                              ),
                            ),
                            const SizedBox(height: 12),

                            // Feature chips
                            Row(
                              children: [
                                _FeatureChip(
                                  icon: Icons.bed_outlined,
                                  label:
                                      '${_propertyData['bedrooms'] ?? 0} Beds',
                                ),
                                const SizedBox(width: 8),
                                _FeatureChip(
                                  icon: Icons.bathtub_outlined,
                                  label:
                                      '${_propertyData['bathrooms'] ?? 0} Baths',
                                ),
                                const SizedBox(width: 8),
                                _FeatureChip(
                                  icon: Icons.square_foot,
                                  label:
                                      '${_propertyData['area_sqft'] ?? 'N/A'} sqft',
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),

                      // ── STATS CARDS ──
                      Container(
                        color: Colors.white,
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            _DetailStatCard(
                              value: '$_totalBookings',
                              label: 'Total\nBookings',
                              icon: Icons.bookmark_outline,
                              color: Colors.deepPurple,
                            ),
                            const SizedBox(width: 10),
                            _DetailStatCard(
                              value: '$_activeBookings',
                              label: 'Active\nBookings',
                              icon: Icons.people_outline,
                              color: Colors.green,
                            ),
                            const SizedBox(width: 10),
                            _DetailStatCard(
                              value: '$_totalReviews',
                              label: 'Total\nReviews',
                              icon: Icons.rate_review_outlined,
                              color: Colors.amber,
                            ),
                            const SizedBox(width: 10),
                            _DetailStatCard(
                              value: _avgRating.toStringAsFixed(1),
                              label: 'Avg\nRating',
                              icon: Icons.star_rounded,
                              color: Colors.orange,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),

                      // ── ADMIN ACTION BUTTONS ──
                      Container(
                        color: Colors.white,
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: _isUpdating
                                    ? null
                                    : _toggleAvailability,
                                icon: Icon(
                                  (_propertyData['isAvailable'] ?? true)
                                      ? Icons.visibility_off
                                      : Icons.visibility,
                                  color: Colors.white,
                                  size: 18,
                                ),
                                label: Text(
                                  (_propertyData['isAvailable'] ?? true)
                                      ? 'Mark Unavailable'
                                      : 'Mark Available',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor:
                                      (_propertyData['isAvailable'] ?? true)
                                      ? Colors.orange
                                      : Colors.green,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: _deleteProperty,
                                icon: const Icon(
                                  Icons.delete_outline,
                                  color: Colors.white,
                                  size: 18,
                                ),
                                label: const Text(
                                  'Delete Property',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.red,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),

                      // ── TABS ──
                      Container(
                        color: Colors.white,
                        child: TabBar(
                          controller: _tabController,
                          labelColor: Colors.deepPurple,
                          unselectedLabelColor: Colors.grey,
                          indicatorColor: Colors.deepPurple,
                          labelStyle: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                          isScrollable: true,
                          tabs: const [
                            Tab(text: 'Details'),
                            Tab(text: 'Landlord'),
                            Tab(text: 'Bookings'),
                            Tab(text: 'Reviews'),
                          ],
                        ),
                      ),

                      // Tab content
                      SizedBox(
                        height: 500,
                        child: TabBarView(
                          controller: _tabController,
                          children: [
                            _DetailsTab(data: _propertyData),
                            _LandlordTab(
                              data: _landlordData,
                              landlordId: _propertyData['landlordId'] ?? '',
                            ),
                            _BookingsTab(propertyId: widget.propertyId),
                            _ReviewsTab(propertyId: widget.propertyId),
                          ],
                        ),
                      ),
                      const SizedBox(height: 30),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildImageGallery() {
    final images = List<String>.from(_propertyData['images'] ?? []);
    if (images.isEmpty) {
      return Container(
        color: Colors.deepPurple.shade100,
        child: const Center(
          child: Icon(Icons.home, size: 80, color: Colors.deepPurple),
        ),
      );
    }
    return PageView.builder(
      itemCount: images.length,
      itemBuilder: (context, index) => Image.network(
        images[index],
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => Container(
          color: Colors.deepPurple.shade100,
          child: const Icon(Icons.broken_image, size: 50, color: Colors.grey),
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════
//  TAB 1 — DETAILS
// ══════════════════════════════════════════
class _DetailsTab extends StatelessWidget {
  final Map<String, dynamic> data;
  const _DetailsTab({required this.data});

  @override
  Widget build(BuildContext context) {
    final amenities = List<String>.from(data['amenities'] ?? []);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionLabel(label: 'Description'),
          const SizedBox(height: 8),
          Text(
            data['description'] ?? 'No description.',
            style: const TextStyle(
              fontSize: 13,
              color: Colors.black87,
              height: 1.7,
            ),
          ),
          const SizedBox(height: 20),

          const _SectionLabel(label: 'Property Details'),
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              children: [
                _DetailRow(label: 'Type', value: data['type'] ?? 'N/A'),
                _DetailRow(label: 'City', value: data['city'] ?? 'N/A'),
                _DetailRow(label: 'Area', value: data['area'] ?? 'N/A'),
                _DetailRow(
                  label: 'Bedrooms',
                  value: '${data['bedrooms'] ?? 0}',
                ),
                _DetailRow(
                  label: 'Bathrooms',
                  value: '${data['bathrooms'] ?? 0}',
                ),
                _DetailRow(
                  label: 'Size',
                  value: '${data['area_sqft'] ?? 'N/A'} sqft',
                ),
                _DetailRow(label: 'Floor', value: data['floor'] ?? 'N/A'),
                _DetailRow(
                  label: 'Furnished',
                  value: data['isFurnished'] == true ? 'Yes' : 'No',
                ),
                _DetailRow(
                  label: 'Parking',
                  value: data['hasParking'] == true ? 'Yes' : 'No',
                ),
                _DetailRow(
                  label: 'Price / Month',
                  value: 'Rs. ${data['price'] ?? '0'}',
                  isLast: true,
                ),
              ],
            ),
          ),

          if (amenities.isNotEmpty) ...[
            const SizedBox(height: 20),
            const _SectionLabel(label: 'Amenities'),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: amenities
                  .map(
                    (a) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.deepPurple.shade50,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.deepPurple.shade100),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.check_circle,
                            color: Colors.deepPurple,
                            size: 13,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            a,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.deepPurple,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],

          const SizedBox(height: 20),
          const _SectionLabel(label: 'System Info'),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              children: [
                _DetailRow(
                  label: 'Listed On',
                  value: _formatTimestamp(data['createdAt']),
                ),
                _DetailRow(
                  label: 'Last Updated',
                  value: _formatTimestamp(data['updatedAt']),
                  isLast: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatTimestamp(dynamic ts) {
    if (ts == null || ts is! Timestamp) return 'N/A';
    final dt = ts.toDate();
    return '${dt.day}/${dt.month}/${dt.year}';
  }
}

// ══════════════════════════════════════════
//  TAB 2 — LANDLORD
// ══════════════════════════════════════════
class _LandlordTab extends StatelessWidget {
  final Map<String, dynamic> data;
  final String landlordId;
  const _LandlordTab({required this.data, required this.landlordId});

  @override
  Widget build(BuildContext context) {
    final name = data['name'] ?? 'Landlord';
    final email = data['email'] ?? 'N/A';
    final phone = data['phone'] ?? 'N/A';
    final image = data['profileImage'] ?? '';
    final cnic = data['cnic'] ?? 'N/A';
    final address = data['address'] ?? 'N/A';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Profile card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 36,
                  backgroundColor: Colors.deepPurple.shade100,
                  backgroundImage: image.isNotEmpty
                      ? NetworkImage(image)
                      : null,
                  child: image.isEmpty
                      ? const Icon(
                          Icons.person,
                          color: Colors.deepPurple,
                          size: 36,
                        )
                      : null,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.deepPurple.shade50,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Text(
                          'Landlord',
                          style: TextStyle(
                            color: Colors.deepPurple,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Contact details
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              children: [
                _ContactRow(
                  icon: Icons.email_outlined,
                  label: 'Email',
                  value: email,
                ),
                _ContactRow(
                  icon: Icons.phone_outlined,
                  label: 'Phone',
                  value: phone,
                ),
                _ContactRow(
                  icon: Icons.credit_card_outlined,
                  label: 'CNIC',
                  value: cnic,
                ),
                _ContactRow(
                  icon: Icons.home_outlined,
                  label: 'Address',
                  value: address,
                  isLast: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Landlord's properties count
          FutureBuilder<QuerySnapshot>(
            future: FirebaseFirestore.instance
                .collection('properties')
                .where('landlordId', isEqualTo: landlordId)
                .get(),
            builder: (context, snap) {
              final count = snap.data?.docs.length ?? 0;
              return Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.deepPurple.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.deepPurple.shade100),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.home_work_outlined,
                      color: Colors.deepPurple,
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'This landlord has $count total listed ${count == 1 ? 'property' : 'properties'}.',
                      style: const TextStyle(
                        color: Colors.deepPurple,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════
//  TAB 3 — BOOKINGS
// ══════════════════════════════════════════
class _BookingsTab extends StatelessWidget {
  final String propertyId;
  const _BookingsTab({required this.propertyId});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('bookings')
          .where('propertyId', isEqualTo: propertyId)
          .orderBy('createdAt', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: Colors.deepPurple),
          );
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.bookmark_outline, size: 50, color: Colors.grey),
                SizedBox(height: 12),
                Text(
                  'No bookings for this property.',
                  style: TextStyle(color: Colors.grey),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: snapshot.data!.docs.length,
          itemBuilder: (context, index) {
            final data =
                snapshot.data!.docs[index].data() as Map<String, dynamic>? ??
                {};
            return _AdminBookingCard(data: data);
          },
        );
      },
    );
  }
}

class _AdminBookingCard extends StatelessWidget {
  final Map<String, dynamic> data;
  const _AdminBookingCard({required this.data});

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
              Text(
                data['tenantName'] ?? 'Tenant',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: statusColor),
                ),
                child: Text(
                  status,
                  style: TextStyle(
                    fontSize: 11,
                    color: statusColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Move-in: ${data['moveInDate'] ?? 'N/A'}',
            style: const TextStyle(fontSize: 12, color: Colors.grey),
          ),
          Text(
            'Duration: ${data['durationMonths'] ?? 'N/A'} months',
            style: const TextStyle(fontSize: 12, color: Colors.grey),
          ),
          Text(
            'Total: Rs. ${data['totalRent'] ?? '0'}',
            style: const TextStyle(
              fontSize: 12,
              color: Colors.deepPurple,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (dateStr.isNotEmpty)
            Text(
              'Booked on: $dateStr',
              style: const TextStyle(fontSize: 11, color: Colors.grey),
            ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════
//  TAB 4 — REVIEWS
// ══════════════════════════════════════════
class _ReviewsTab extends StatelessWidget {
  final String propertyId;
  const _ReviewsTab({required this.propertyId});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('reviews')
          .where('propertyId', isEqualTo: propertyId)
          .orderBy('createdAt', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: Colors.deepPurple),
          );
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.star_outline, size: 50, color: Colors.grey),
                SizedBox(height: 12),
                Text('No reviews yet.', style: TextStyle(color: Colors.grey)),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: snapshot.data!.docs.length,
          itemBuilder: (context, index) {
            final data =
                snapshot.data!.docs[index].data() as Map<String, dynamic>? ??
                {};
            final docId = snapshot.data!.docs[index].id;
            return _AdminReviewCard(data: data, reviewId: docId);
          },
        );
      },
    );
  }
}

class _AdminReviewCard extends StatelessWidget {
  final Map<String, dynamic> data;
  final String reviewId;
  const _AdminReviewCard({required this.data, required this.reviewId});

  void _deleteReview(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete Review'),
        content: const Text('Delete this review permanently?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await FirebaseFirestore.instance
          .collection('reviews')
          .doc(reviewId)
          .delete();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Review deleted.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final rating = double.tryParse(data['rating']?.toString() ?? '0') ?? 0;
    final createdAt = data['createdAt'];
    String dateStr = '';
    if (createdAt is Timestamp) {
      final dt = createdAt.toDate();
      dateStr = '${dt.day}/${dt.month}/${dt.year}';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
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
              Text(
                data['tenantName'] ?? 'Tenant',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              Row(
                children: [
                  Text(
                    dateStr,
                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () => _deleteReview(context),
                    child: const Icon(
                      Icons.delete_outline,
                      color: Colors.red,
                      size: 18,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: List.generate(
              5,
              (i) => Icon(
                i < rating.round()
                    ? Icons.star_rounded
                    : Icons.star_outline_rounded,
                color: Colors.amber,
                size: 16,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            data['review'] ?? '',
            style: const TextStyle(
              fontSize: 13,
              color: Colors.black87,
              height: 1.5,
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

class _StatBadge extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final Color bgColor;

  const _StatBadge({
    required this.label,
    required this.value,
    required this.color,
    required this.bgColor,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                color: color,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              label,
              style: TextStyle(color: color.withOpacity(0.8), fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniChip extends StatelessWidget {
  final IconData icon;
  final String label;
  const _MiniChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 13, color: Colors.grey),
        const SizedBox(width: 3),
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final bool compact;

  const _ActionButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(
          vertical: 7,
          horizontal: compact ? 10 : 0,
        ),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: compact
            ? Icon(icon, color: color, size: 18)
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: color, size: 14),
                  const SizedBox(width: 4),
                  Text(
                    label,
                    style: TextStyle(
                      color: color,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String label;
  final Color color;
  final IconData icon;

  const _StatusChip({
    required this.label,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 13),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _FeatureChip extends StatelessWidget {
  final IconData icon;
  final String label;
  const _FeatureChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.deepPurple.shade50,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.deepPurple),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: Colors.deepPurple,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

// Renamed from _StatCard to _DetailStatCard to avoid conflict
class _DetailStatCard extends StatelessWidget {
  final String value;
  final String label;
  final IconData icon;
  final Color color;

  const _DetailStatCard({
    required this.value,
    required this.label,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.2)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: color,
              ),
            ),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 10, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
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
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  final bool isLast;
  const _DetailRow({
    required this.label,
    required this.value,
    this.isLast = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: const TextStyle(color: Colors.grey, fontSize: 13),
              ),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
            ],
          ),
        ),
        if (!isLast)
          Divider(
            height: 1,
            indent: 14,
            endIndent: 14,
            color: Colors.grey.shade100,
          ),
      ],
    );
  }
}

class _ContactRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool isLast;
  const _ContactRow({
    required this.icon,
    required this.label,
    required this.value,
    this.isLast = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(icon, color: Colors.deepPurple, size: 18),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(color: Colors.grey, fontSize: 11),
                  ),
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (!isLast)
          Divider(
            height: 1,
            indent: 44,
            endIndent: 14,
            color: Colors.grey.shade100,
          ),
      ],
    );
  }
}
