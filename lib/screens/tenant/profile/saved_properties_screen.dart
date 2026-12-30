// saved_properties_screen.dart
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../home/tenant_home_screen.dart';

class SavedPropertiesScreen extends StatefulWidget {
  const SavedPropertiesScreen({Key? key}) : super(key: key);

  @override
  State<SavedPropertiesScreen> createState() => _SavedPropertiesScreenState();
}

class _SavedPropertiesScreenState extends State<SavedPropertiesScreen> {
  bool _isGridView = false;
  String _sortBy = 'newest'; // newest, price_low, price_high
  bool _isLoading = true;

  // Loaded saved + property data
  List<_SavedPropertyItem> _items = [];

  @override
  void initState() {
    super.initState();
    _loadSavedProperties();
  }

  // ✅ Load saved properties with full property details
  Future<void> _loadSavedProperties() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    setState(() => _isLoading = true);

    try {
      // Fetch saved doc IDs
      final savedSnap = await FirebaseFirestore.instance
          .collection('saved_properties')
          .where('tenantId', isEqualTo: uid)
          .orderBy('savedAt', descending: true)
          .get();

      if (savedSnap.docs.isEmpty) {
        if (mounted) setState(() => _isLoading = false);
        return;
      }

      // Fetch each property document
      final List<_SavedPropertyItem> items = [];
      for (var savedDoc in savedSnap.docs) {
        // ✅ Null-safe
        final savedData = savedDoc.data() as Map<String, dynamic>? ?? {};
        final propertyId = savedData['propertyId'] ?? '';
        final savedAt = savedData['savedAt'];

        if (propertyId.isEmpty) continue;

        final propDoc = await FirebaseFirestore.instance
            .collection('properties')
            .doc(propertyId)
            .get();

        if (!propDoc.exists) continue;

        // ✅ Null-safe
        final propData = propDoc.data() as Map<String, dynamic>? ?? {};

        items.add(_SavedPropertyItem(
          savedDocId: savedDoc.id,
          propertyId: propertyId,
          propertyData: propData,
          savedAt: savedAt,
        ));
      }

      if (mounted) {
        setState(() {
          _items = items;
          _isLoading = false;
        });
        _applySorting();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to load saved properties: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // ── Apply sorting ──
  void _applySorting() {
    setState(() {
      switch (_sortBy) {
        case 'price_low':
          _items.sort((a, b) {
            final aPrice =
                int.tryParse(a.propertyData['price']?.toString() ?? '0') ?? 0;
            final bPrice =
                int.tryParse(b.propertyData['price']?.toString() ?? '0') ?? 0;
            return aPrice.compareTo(bPrice);
          });
          break;
        case 'price_high':
          _items.sort((a, b) {
            final aPrice =
                int.tryParse(a.propertyData['price']?.toString() ?? '0') ?? 0;
            final bPrice =
                int.tryParse(b.propertyData['price']?.toString() ?? '0') ?? 0;
            return bPrice.compareTo(aPrice);
          });
          break;
        case 'newest':
        default:
          // Already ordered by savedAt from Firestore
          break;
      }
    });
  }

  // ✅ Unsave a property
  Future<void> _unsaveProperty(String savedDocId, String propertyTitle) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Remove Property'),
        content: Text('Remove "$propertyTitle" from your saved list?'),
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
            child: const Text('Remove', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    await FirebaseFirestore.instance
        .collection('saved_properties')
        .doc(savedDocId)
        .delete();

    if (mounted) {
      setState(() {
        _items.removeWhere((item) => item.savedDocId == savedDocId);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('"$propertyTitle" removed from saved list.'),
          backgroundColor: Colors.orange,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  // ── Sort bottom sheet ──
  void _showSortSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Container(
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
            const SizedBox(height: 16),
            _SortOption(
              label: 'Newest Saved',
              icon: Icons.access_time,
              isSelected: _sortBy == 'newest',
              onTap: () {
                setState(() => _sortBy = 'newest');
                _applySorting();
                Navigator.pop(context);
              },
            ),
            _SortOption(
              label: 'Price: Low to High',
              icon: Icons.arrow_upward,
              isSelected: _sortBy == 'price_low',
              onTap: () {
                setState(() => _sortBy = 'price_low');
                _applySorting();
                Navigator.pop(context);
              },
            ),
            _SortOption(
              label: 'Price: High to Low',
              icon: Icons.arrow_downward,
              isSelected: _sortBy == 'price_high',
              onTap: () {
                setState(() => _sortBy = 'price_high');
                _applySorting();
                Navigator.pop(context);
              },
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: Text(
          _isLoading
              ? 'Saved Properties'
              : 'Saved Properties (${_items.length})',
          style:
              const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.deepPurple,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
        actions: [
          // Sort button
          if (_items.isNotEmpty)
            IconButton(
              onPressed: _showSortSheet,
              icon: const Icon(Icons.sort, color: Colors.white),
              tooltip: 'Sort',
            ),
          // Toggle grid / list
          if (_items.isNotEmpty)
            IconButton(
              onPressed: () => setState(() => _isGridView = !_isGridView),
              icon: Icon(
                _isGridView
                    ? Icons.view_list_outlined
                    : Icons.grid_view_outlined,
                color: Colors.white,
              ),
              tooltip: _isGridView ? 'List View' : 'Grid View',
            ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Colors.deepPurple))
          : _items.isEmpty
              ? _buildEmptyState()
              : RefreshIndicator(
                  color: Colors.deepPurple,
                  onRefresh: _loadSavedProperties,
                  child: _isGridView ? _buildGridView() : _buildListView(),
                ),
    );
  }

  // ══════════════════════════════
  //  LIST VIEW
  // ══════════════════════════════
  Widget _buildListView() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _items.length,
      itemBuilder: (context, index) {
        final item = _items[index];
        return _SavedListCard(
          item: item,
          onUnsave: () => _unsaveProperty(
            item.savedDocId,
            item.propertyData['title'] ?? 'Property',
          ),
        );
      },
    );
  }

  // ══════════════════════════════
  //  GRID VIEW
  // ══════════════════════════════
  Widget _buildGridView() {
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.72,
      ),
      itemCount: _items.length,
      itemBuilder: (context, index) {
        final item = _items[index];
        return _SavedGridCard(
          item: item,
          onUnsave: () => _unsaveProperty(
            item.savedDocId,
            item.propertyData['title'] ?? 'Property',
          ),
        );
      },
    );
  }

  // ── Empty state ──
  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.bookmark_outline, size: 80, color: Colors.grey.shade300),
            const SizedBox(height: 20),
            const Text(
              'No Saved Properties',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.black54,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Tap the bookmark icon on any property\nto save it for later.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey, fontSize: 13, height: 1.6),
            ),
          ],
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════
//  DATA MODEL
// ══════════════════════════════════════════
class _SavedPropertyItem {
  final String savedDocId;
  final String propertyId;
  final Map<String, dynamic> propertyData;
  final dynamic savedAt;

  _SavedPropertyItem({
    required this.savedDocId,
    required this.propertyId,
    required this.propertyData,
    this.savedAt,
  });
}

// ══════════════════════════════════════════
//  SAVED LIST CARD
// ══════════════════════════════════════════
class _SavedListCard extends StatelessWidget {
  final _SavedPropertyItem item;
  final VoidCallback onUnsave;

  const _SavedListCard({
    required this.item,
    required this.onUnsave,
  });

  @override
  Widget build(BuildContext context) {
    final data = item.propertyData;
    final images = List<String>.from(data['images'] ?? []);
    final imageUrl = images.isNotEmpty ? images[0] : '';

    // Saved date
    String savedDateStr = '';
    if (item.savedAt != null && item.savedAt is Timestamp) {
      final dt = (item.savedAt as Timestamp).toDate();
      savedDateStr = 'Saved ${dt.day}/${dt.month}/${dt.year}';
    }

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PropertyDetailScreen(
              data: data,
              propertyId: item.propertyId,
            ),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.shade200,
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            // ── Thumbnail ──
            ClipRRect(
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16),
                bottomLeft: Radius.circular(16),
              ),
              child: imageUrl.isNotEmpty
                  ? Image.network(
                      imageUrl,
                      width: 110,
                      height: 120,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => _thumbPlaceholder(),
                    )
                  : _thumbPlaceholder(),
            ),

            // ── Details ──
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title + unsave
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            data['title'] ?? 'Property',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: Colors.black87,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        // Unsave button
                        GestureDetector(
                          onTap: onUnsave,
                          child: const Icon(Icons.bookmark,
                              color: Colors.deepPurple, size: 20),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),

                    // Location
                    Row(
                      children: [
                        const Icon(Icons.location_on_outlined,
                            size: 12, color: Colors.grey),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            '${data['area'] ?? ''}, ${data['city'] ?? ''}',
                            style: const TextStyle(
                                fontSize: 11, color: Colors.grey),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),

                    // Type badge
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.deepPurple.shade50,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        data['type'] ?? '',
                        style: const TextStyle(
                          fontSize: 10,
                          color: Colors.deepPurple,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Price
                    Text(
                      'Rs. ${data['price'] ?? '0'} / mo',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.deepPurple,
                      ),
                    ),

                    // Saved date
                    if (savedDateStr.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        savedDateStr,
                        style:
                            const TextStyle(fontSize: 10, color: Colors.grey),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _thumbPlaceholder() {
    return Container(
      width: 110,
      height: 120,
      color: Colors.deepPurple.shade50,
      child: const Icon(Icons.home, size: 36, color: Colors.deepPurple),
    );
  }
}

// ══════════════════════════════════════════
//  SAVED GRID CARD
// ══════════════════════════════════════════
class _SavedGridCard extends StatelessWidget {
  final _SavedPropertyItem item;
  final VoidCallback onUnsave;

  const _SavedGridCard({
    required this.item,
    required this.onUnsave,
  });

  @override
  Widget build(BuildContext context) {
    final data = item.propertyData;
    final images = List<String>.from(data['images'] ?? []);
    final imageUrl = images.isNotEmpty ? images[0] : '';

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PropertyDetailScreen(
              data: data,
              propertyId: item.propertyId,
            ),
          ),
        );
      },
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
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Image ──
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
                          height: 120,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => _gridPlaceholder(),
                        )
                      : _gridPlaceholder(),
                ),
                // Unsave button top-right
                Positioned(
                  top: 8,
                  right: 8,
                  child: GestureDetector(
                    onTap: onUnsave,
                    child: Container(
                      padding: const EdgeInsets.all(5),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.bookmark,
                          color: Colors.deepPurple, size: 16),
                    ),
                  ),
                ),
                // Type badge bottom-left
                Positioned(
                  bottom: 8,
                  left: 8,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.deepPurple,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      data['type'] ?? '',
                      style: const TextStyle(
                        fontSize: 10,
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),

            // ── Info ──
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      data['title'] ?? 'Property',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        color: Colors.black87,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        const Icon(Icons.location_on_outlined,
                            size: 11, color: Colors.grey),
                        const SizedBox(width: 2),
                        Expanded(
                          child: Text(
                            data['city'] ?? '',
                            style: const TextStyle(
                                fontSize: 11, color: Colors.grey),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    Text(
                      'Rs. ${data['price'] ?? '0'}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: Colors.deepPurple,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _gridPlaceholder() {
    return Container(
      height: 120,
      width: double.infinity,
      color: Colors.deepPurple.shade50,
      child: const Icon(Icons.home, size: 40, color: Colors.deepPurple),
    );
  }
}

// ══════════════════════════════════════════
//  SORT OPTION TILE
// ══════════════════════════════════════════
class _SortOption extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  const _SortOption({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: isSelected ? Colors.deepPurple.shade50 : Colors.grey.shade100,
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          color: isSelected ? Colors.deepPurple : Colors.grey,
          size: 20,
        ),
      ),
      title: Text(
        label,
        style: TextStyle(
          fontSize: 14,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          color: isSelected ? Colors.deepPurple : Colors.black87,
        ),
      ),
      trailing: isSelected
          ? const Icon(Icons.check_circle, color: Colors.deepPurple, size: 20)
          : null,
    );
  }
}
