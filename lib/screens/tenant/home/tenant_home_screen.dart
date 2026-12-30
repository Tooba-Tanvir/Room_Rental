// =============================================================================
//  tenant_home_screen.dart
//  UI Style : Purple theme (matching screenshot)
//  Data: Firebase 'properties' collection
//  UPDATED: 3-state badge — Available / Rented / Not Available
// =============================================================================
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../bookings/my_bookings_screen.dart';
import '../messages/tenant_chat_screen.dart';

// =============================================================================
//  CONSTANTS & THEME
// =============================================================================
const Color _kPrimary      = Color(0xFF6B21A8);
const Color _kPrimaryLight = Color(0xFF7C3AED);
const Color _kAccent       = Color(0xFF9333EA);
const Color _kDark         = Color(0xFF1E1B4B);
const Color _kGrey         = Color(0xFF6B7280);
const Color _kLightGrey    = Color(0xFFF5F3FF);
const Color _kBorder       = Color(0xFFE5E7EB);
const Color _kWhite        = Colors.white;

// =============================================================================
//  STATUS HELPER  — 3 states
// =============================================================================
String _statusLabel(Map<String, dynamic> data) {
  if (data['isRented'] == true) return 'Rented';
  if (data['isAvailable'] == false) return 'Not Available';
  return 'Available';
}

Color _statusColor(Map<String, dynamic> data) {
  if (data['isRented'] == true) return Colors.orange.shade600;
  if (data['isAvailable'] == false) return Colors.red.shade500;
  return Colors.green.shade600;
}

Color _statusBgColor(Map<String, dynamic> data) {
  if (data['isRented'] == true) return Colors.orange.shade50;
  if (data['isAvailable'] == false) return Colors.red.shade50;
  return Colors.green.shade50;
}

Color _statusBorderColor(Map<String, dynamic> data) {
  if (data['isRented'] == true) return Colors.orange.shade300;
  if (data['isAvailable'] == false) return Colors.red.shade300;
  return Colors.green.shade300;
}

IconData _statusIcon(Map<String, dynamic> data) {
  if (data['isRented'] == true) return Icons.key_rounded;
  if (data['isAvailable'] == false) return Icons.cancel_outlined;
  return Icons.check_circle_outline_rounded;
}

// =============================================================================
//  AI SERVICE
// =============================================================================
const String _kAiBaseUrl = 'http://192.168.100.39:5000';
final Map<String, PriceEvaluation> _aiCache = {};

class PropertyAIService {
  static Future<PriceEvaluation> evaluate({
    required String cacheKey,
    required double price,
    required String area,
    required String type,
    int bedrooms  = 2,
    int bathrooms = 1,
    int sizeSqft  = 800,
    bool furnished = false,
  }) async {
    if (_aiCache.containsKey(cacheKey)) return _aiCache[cacheKey]!;
    try {
      final res = await http
          .post(
            Uri.parse('$_kAiBaseUrl/evaluate'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'price'    : price,
              'area'     : area,
              'type'     : type,
              'bedrooms' : bedrooms,
              'bathrooms': bathrooms,
              'size_sqft': sizeSqft,
              'furnished': furnished,
            }),
          )
          .timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final e = PriceEvaluation.fromJson(
            jsonDecode(res.body) as Map<String, dynamic>);
        return _aiCache[cacheKey] = e;
      }
    } catch (_) {}
    return _aiCache[cacheKey] =
        PriceEvaluation.fallback(price: price, area: area);
  }
}

const Map<String, double> _avgPrices = {
  'F-6' : 90000, 'F-7' : 85000, 'F-8' : 50000, 'F-10': 95000,
  'F-11': 90000,  'E-7' : 85000,  'E-11': 80000,  'G-6' : 70000,
  'G-9' : 65000,  'G-10': 65000,  'G-11': 60000,  'G-13': 55000,
  'I-8' : 50000,  'I-9' : 45000,  'I-10': 45000,
  
};

 
class PriceEvaluation {
  final String label, confidence, tip;
  final int    fairPrice;
  final double deviationPct;

  const PriceEvaluation({
    required this.label,
    required this.fairPrice,
    required this.deviationPct,
    required this.confidence,
    required this.tip,
  });

  factory PriceEvaluation.fromJson(Map<String, dynamic> j) => PriceEvaluation(
        label       : j['label'],
        fairPrice   : (j['fair_price'] as num).toInt(),
        deviationPct: (j['deviation_pct'] as num).toDouble(),
        confidence  : j['confidence'],
        tip         : j['tip'],
      );

  factory PriceEvaluation.fallback(
      {required double price, required String area}) {
    final avg = _avgPrices[area] ?? 60000;
    final dev = (price - avg) / avg * 100;
    if (dev < -15)
      return PriceEvaluation(
        label       : 'Good Deal!',
        fairPrice   : avg.toInt(),
        deviationPct: double.parse(dev.toStringAsFixed(1)),
        confidence  : 'medium',
        tip         : 'Below average for $area (est. Rs. ${avg.toStringAsFixed(0)}).',
      );
    if (dev <= 15)
      return PriceEvaluation(
        label       : 'Fair Price!',
        fairPrice   : avg.toInt(),
        deviationPct: double.parse(dev.toStringAsFixed(1)),
        confidence  : 'medium',
        tip         : 'Within normal range for $area.',
      );
    return PriceEvaluation(
      label       : 'Overpriced!',
      fairPrice   : avg.toInt(),
      deviationPct: double.parse(dev.toStringAsFixed(1)),
      confidence  : 'medium',
      tip         : '${dev.toStringAsFixed(0)}% above avg for $area.',
    );
  }

  bool get isGoodDeal  => label.contains('Good');
  bool get isFairPrice => label.contains('Fair');
  bool get isOverpriced => label.contains('Over');
}

// =============================================================================
//  TENANT HOME SCREEN
// =============================================================================
class TenantHomeScreen extends StatefulWidget {
  const TenantHomeScreen({super.key});

  @override
  State<TenantHomeScreen> createState() => _TenantHomeScreenState();
}

class _TenantHomeScreenState extends State<TenantHomeScreen> {
  String   _selectedCategory = 'All';
  String   _selectedSort     = 'Newest';
  Set<String> _savedIds      = {};
  bool     _isLoading        = true;
  String?  _error;

  List<QueryDocumentSnapshot<Map<String, dynamic>>> _properties = [];

  final List<Map<String, dynamic>> _categories = [
    {'label': 'All',       'icon': Icons.apps_rounded},
    {'label': 'Apartment', 'icon': Icons.apartment_rounded},
    {'label': 'Room',      'icon': Icons.single_bed_rounded},
  ];

  @override
  void initState() {
    super.initState();
    _loadSaved();
    _fetchData();
  }

  Future<void> _loadSaved() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      final snap = await FirebaseFirestore.instance
          .collection('saved_properties')
          .where('tenantId', isEqualTo: uid)
          .get();
      if (mounted)
        setState(() {
          _savedIds = snap.docs
              .map((d) {
                final data = d.data() as Map<String, dynamic>? ?? {};
                return data['propertyId']?.toString() ?? '';
              })
              .where((id) => id.isNotEmpty)
              .toSet();
        });
    } catch (_) {}
  }

  Future<void> _fetchData() async {
    if (!mounted) return;
    setState(() { _isLoading = true; _error = null; });
    try {
      final snap =
          await FirebaseFirestore.instance.collection('properties').get();
      if (!mounted) return;
      setState(() { _properties = snap.docs; _isLoading = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = e.toString(); _isLoading = false; });
    }
  }

  Future<void> _toggleSave(String pid) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final ref = FirebaseFirestore.instance.collection('saved_properties');
    if (_savedIds.contains(pid)) {
      final q = await ref
          .where('tenantId', isEqualTo: uid)
          .where('propertyId', isEqualTo: pid)
          .get();
      for (var d in q.docs) await d.reference.delete();
      if (mounted) setState(() => _savedIds.remove(pid));
    } else {
      await ref.add({
        'tenantId'  : uid,
        'propertyId': pid,
        'savedAt'   : FieldValue.serverTimestamp(),
      });
      if (mounted) setState(() => _savedIds.add(pid));
    }
  }

  List<QueryDocumentSnapshot> get _sorted {
    final list = List<QueryDocumentSnapshot>.from(_properties);

    final filtered = _selectedCategory == 'All'
        ? list
        : list.where((doc) {
            final data = doc.data() as Map<String, dynamic>;
            return (data['type']?.toString() ?? '') == _selectedCategory;
          }).toList();

    switch (_selectedSort) {
      case 'Newest':
        filtered.sort((a, b) {
          final at = (a.data() as Map)['createdAt'];
          final bt = (b.data() as Map)['createdAt'];
          if (at == null && bt == null) return 0;
          if (at == null) return 1;
          if (bt == null) return -1;
          return (bt as Timestamp).compareTo(at as Timestamp);
        });
        break;
      case 'Oldest':
        filtered.sort((a, b) {
          final at = (a.data() as Map)['createdAt'];
          final bt = (b.data() as Map)['createdAt'];
          if (at == null && bt == null) return 0;
          if (at == null) return 1;
          if (bt == null) return -1;
          return (at as Timestamp).compareTo(bt as Timestamp);
        });
        break;
      case 'Price: Low to High':
        filtered.sort((a, b) {
          final ap = double.tryParse((a.data() as Map)['price']?.toString() ?? '0') ?? 0;
          final bp = double.tryParse((b.data() as Map)['price']?.toString() ?? '0') ?? 0;
          return ap.compareTo(bp);
        });
        break;
      case 'Price: High to Low':
        filtered.sort((a, b) {
          final ap = double.tryParse((a.data() as Map)['price']?.toString() ?? '0') ?? 0;
          final bp = double.tryParse((b.data() as Map)['price']?.toString() ?? '0') ?? 0;
          return bp.compareTo(ap);
        });
        break;
    }
    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F3FF),
      body: Column(
        children: [
          _buildPurpleHeader(),
          _buildCategoryBar(),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildPurpleHeader() {
    return Container(
      decoration: const BoxDecoration(color: _kPrimary),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Find Your Home',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      letterSpacing: -0.5,
                    ),
                  ),
                  Row(
                    children: [
                      GestureDetector(
                        onTap: () => Navigator.push(context,
                            MaterialPageRoute(
                                builder: (_) => const MyBookingsScreen())),
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          child: const Icon(Icons.bookmark_border_rounded,
                              color: Colors.white, size: 24),
                        ),
                      ),
                      GestureDetector(
                        onTap: _showSortSheet,
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          child: const Icon(Icons.sort_rounded,
                              color: Colors.white, size: 24),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 16),
              GestureDetector(
                onTap: () async {
                  await Navigator.push(context,
                      MaterialPageRoute(
                          builder: (_) => const PropertySearchScreen()));
                  _fetchData();
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.08),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.search_rounded, color: _kGrey, size: 20),
                      const SizedBox(width: 10),
                      Text('Search by title or area...',
                          style: TextStyle(color: _kGrey, fontSize: 14)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryBar() {
    return Container(
      color: Colors.white,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _categories.map((cat) {
                        final selected = _selectedCategory == cat['label'];
                        return GestureDetector(
                          onTap: () => setState(
                              () => _selectedCategory = cat['label'] as String),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            margin: const EdgeInsets.only(right: 8),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 8),
                            decoration: BoxDecoration(
                              color: selected ? _kPrimary : Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                  color: selected ? _kPrimary : _kBorder),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (selected)
                                  const Icon(Icons.check,
                                      size: 14, color: Colors.white),
                                if (selected) const SizedBox(width: 4),
                                Text(cat['label'] as String,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: selected ? Colors.white : _kGrey,
                                    )),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: _showSortSheet,
                  child: Row(
                    children: [
                      Text(_selectedSort.split(':')[0],
                          style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: _kDark)),
                      const SizedBox(width: 4),
                      const Icon(Icons.sort_rounded, color: _kDark, size: 18),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: _kBorder),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading)
      return const Center(
          child: CircularProgressIndicator(color: _kPrimary, strokeWidth: 2));

    if (_error != null)
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.cloud_off_rounded, size: 56, color: Colors.red.shade300),
              const SizedBox(height: 16),
              const Text('Failed to load properties.',
                  style: TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w600, color: _kDark)),
              const SizedBox(height: 8),
              Text(_error!,
                  style: const TextStyle(fontSize: 12, color: _kGrey),
                  textAlign: TextAlign.center),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: _fetchData,
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Retry'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _kPrimary,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ],
          ),
        ),
      );

    if (_properties.isEmpty)
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.home_work_outlined,
                size: 60, color: Colors.grey.shade300),
            const SizedBox(height: 14),
            Text('No properties found',
                style: TextStyle(
                    color: _kGrey,
                    fontSize: 16,
                    fontWeight: FontWeight.w500)),
            const SizedBox(height: 6),
            TextButton(
              onPressed: _fetchData,
              child:
                  const Text('Refresh', style: TextStyle(color: _kPrimary)),
            ),
          ],
        ),
      );

    final docs = _sorted;

    if (docs.isEmpty)
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.filter_list_off_rounded,
                size: 60, color: Colors.grey.shade300),
            const SizedBox(height: 14),
            Text('No "$_selectedCategory" listings found',
                style: TextStyle(
                    color: _kGrey,
                    fontSize: 16,
                    fontWeight: FontWeight.w500)),
            const SizedBox(height: 6),
            TextButton(
              onPressed: () =>
                  setState(() => _selectedCategory = 'All'),
              child: const Text('Show all',
                  style: TextStyle(color: _kPrimary)),
            ),
          ],
        ),
      );

    return RefreshIndicator(
      color: _kPrimary,
      onRefresh: _fetchData,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        itemCount: docs.length,
        itemBuilder: (_, i) {
          final doc  = docs[i];
          final data = doc.data() as Map<String, dynamic>;
          return _PurplePropertyCard(
            key: ValueKey(doc.id),
            data: data,
            propertyId: doc.id,
            isSaved: _savedIds.contains(doc.id),
            onToggleSave: () => _toggleSave(doc.id),
          );
        },
      ),
    );
  }

  void _showSortSheet() {
    final opts = [
      'Newest', 'Oldest', 'Price: Low to High', 'Price: High to Low'
    ];
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                  color: _kBorder,
                  borderRadius: BorderRadius.circular(2))),
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Sort by',
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: _kDark))),
          ),
          ...opts.map((o) => ListTile(
                title: Text(o,
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: _selectedSort == o ? _kPrimary : _kDark)),
                trailing: _selectedSort == o
                    ? const Icon(Icons.check_rounded, color: _kPrimary)
                    : null,
                onTap: () {
                  Navigator.pop(context);
                  setState(() => _selectedSort = o);
                },
              )),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}

// =============================================================================
//  PURPLE PROPERTY CARD
// =============================================================================
class _PurplePropertyCard extends StatefulWidget {
  final Map<String, dynamic> data;
  final String      propertyId;
  final bool        isSaved;
  final VoidCallback onToggleSave;

  const _PurplePropertyCard({
    Key? key,
    required this.data,
    required this.propertyId,
    required this.isSaved,
    required this.onToggleSave,
  }) : super(key: key);

  @override
  State<_PurplePropertyCard> createState() => _PurplePropertyCardState();
}

class _PurplePropertyCardState extends State<_PurplePropertyCard> {
  PriceEvaluation? _eval;
  int _imgIndex = 0;
  late PageController _pc;

  @override
  void initState() {
    super.initState();
    _pc = PageController();
    _fetchEval();
  }

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  Future<void> _fetchEval() async {
    final d     = widget.data;
    final price = double.tryParse(d['price']?.toString() ?? '0') ?? 0;
    final eval  = await PropertyAIService.evaluate(
      cacheKey  : widget.propertyId,
      price     : price,
      area      : d['area']?.toString()      ?? 'Other',
      type      : d['type']?.toString()      ?? 'Apartment',
      bedrooms  : int.tryParse(d['bedrooms']?.toString()  ?? '2') ?? 2,
      bathrooms : int.tryParse(d['bathrooms']?.toString() ?? '1') ?? 1,
      sizeSqft  : int.tryParse(d['size_sqft']?.toString() ?? '800') ?? 800,
      furnished : d['furnished'] == true,
    );
    if (mounted) setState(() => _eval = eval);
  }

  @override
  Widget build(BuildContext context) {
    final images   = List<String>.from(widget.data['images'] ?? []);
    final price    = num.tryParse(widget.data['price']?.toString() ?? '0') ?? 0;
    final title    = widget.data['title']    ?? 'Property';
    final area     = widget.data['area']     ?? '';
    final city     = widget.data['city']     ?? '';
    final type     = widget.data['type']     ?? '';
    final bedrooms = widget.data['bedrooms']?.toString()  ?? '';
    final bathrooms= widget.data['bathrooms']?.toString() ?? '';
    final location = [area, city].where((s) => s.isNotEmpty).join(', ');

    // ── 3-state status ──
    final sLabel  = _statusLabel(widget.data);
    final sColor  = _statusColor(widget.data);

    return GestureDetector(
      onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => PropertyDetailScreen(
                  propertyId: widget.propertyId, data: widget.data))),
      child: Container(
        margin: const EdgeInsets.only(bottom: 20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
                color : _kPrimary.withOpacity(0.08),
                blurRadius: 16,
                offset: const Offset(0, 4)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── IMAGE ──
            Stack(
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.only(
                    topLeft : Radius.circular(16),
                    topRight: Radius.circular(16),
                  ),
                  child: SizedBox(
                    height: 200,
                    child: images.isNotEmpty
                        ? PageView.builder(
                            controller: _pc,
                            itemCount: images.length,
                            onPageChanged: (i) =>
                                setState(() => _imgIndex = i),
                            itemBuilder: (_, i) => Image.network(
                              images[i],
                              fit: BoxFit.cover,
                              width: double.infinity,
                              errorBuilder: (_, __, ___) => _imgFallback(),
                            ),
                          )
                        : _imgFallback(),
                  ),
                ),
                // Type badge
                Positioned(
                  top: 12, left: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: _kPrimary,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(type,
                        style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Colors.white)),
                  ),
                ),
                // ── Status badge (Available / Rented / Not Available) ──
                Positioned(
                  top: 46, left: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: sColor,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      sLabel,
                      style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: Colors.white),
                    ),
                  ),
                ),
                // Bookmark
                Positioned(
                  top: 8, right: 8,
                  child: GestureDetector(
                    onTap: widget.onToggleSave,
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.9),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        widget.isSaved
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_border_rounded,
                        color: widget.isSaved ? _kPrimary : _kGrey,
                        size: 20,
                      ),
                    ),
                  ),
                ),
                // Dot indicators
                if (images.length > 1)
                  Positioned(
                    bottom: 10, left: 0, right: 0,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(
                          images.length,
                          (i) => AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                margin:
                                    const EdgeInsets.symmetric(horizontal: 3),
                                width : _imgIndex == i ? 18 : 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: _imgIndex == i
                                      ? Colors.white
                                      : Colors.white.withOpacity(0.6),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              )),
                    ),
                  ),
              ],
            ),

            // ── INFO ──
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title,
                                style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: _kDark),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis),
                            const SizedBox(height: 4),
                            if (location.isNotEmpty)
                              Row(children: [
                                const Icon(Icons.location_on_outlined,
                                    size: 13, color: _kPrimary),
                                const SizedBox(width: 2),
                                Expanded(
                                    child: Text(location,
                                        style: const TextStyle(
                                            fontSize: 12, color: _kGrey),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis)),
                              ]),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          RichText(
                            text: TextSpan(children: [
                              TextSpan(
                                  text:
                                      'Rs. ${_formatPrice(price.toDouble())}',
                                  style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: _kPrimary)),
                              const TextSpan(
                                  text: '/mo',
                                  style: TextStyle(
                                      fontSize: 11,
                                      color: _kGrey,
                                      fontWeight: FontWeight.w400)),
                            ]),
                          ),
                          if (_eval != null) ...[
                            const SizedBox(height: 4),
                            _AiChipSmall(eval: _eval!),
                          ],
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Divider(height: 1, color: _kBorder),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _InfoPill(
                          icon: Icons.bed_outlined,
                          label: '$bedrooms bed'),
                      const SizedBox(width: 8),
                      _InfoPill(
                          icon: Icons.bathtub_outlined,
                          label: '$bathrooms bath'),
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

  Widget _imgFallback() => Container(
      height: 200,
      color: _kLightGrey,
      child: Center(
          child: Icon(Icons.home_rounded,
              size: 60, color: _kPrimary.withOpacity(0.3))));

  String _formatPrice(double p) {
    if (p >= 100000) return '${(p / 1000).toStringAsFixed(0)}k';
    return p.toStringAsFixed(0);
  }
}

class _InfoPill extends StatelessWidget {
  final IconData icon;
  final String   label;
  const _InfoPill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: _kLightGrey,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 13, color: _kPrimary),
          const SizedBox(width: 4),
          Text(label,
              style: const TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w500, color: _kDark)),
        ]),
      );
}

class _AiChipSmall extends StatelessWidget {
  final PriceEvaluation eval;
  const _AiChipSmall({required this.eval});

  @override
  Widget build(BuildContext context) {
    final Color fg = eval.isGoodDeal
        ? Colors.green
        : eval.isFairPrice
            ? Colors.orange
            : Colors.redAccent;
    return Tooltip(
      message: eval.tip,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: fg.withOpacity(0.1),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: fg.withOpacity(0.3)),
        ),
        child: Text(eval.label,
            style: TextStyle(
                fontSize: 10, fontWeight: FontWeight.w700, color: fg)),
      ),
    );
  }
}

// =============================================================================
//  PROPERTY SEARCH SCREEN
// =============================================================================
class PropertySearchScreen extends StatefulWidget {
  const PropertySearchScreen({Key? key}) : super(key: key);
  @override
  State<PropertySearchScreen> createState() => _PropertySearchScreenState();
}

class _PropertySearchScreenState extends State<PropertySearchScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _cityCtrl   = TextEditingController();

  String _searchQuery    = '';
  String _selectedType   = 'All';
  int    _minPrice       = 0;
  int    _maxPrice       = 200000;
  int    _selectedBeds   = 0;
  bool   _showFilters    = false;
  bool   _isSearching    = false;
  Timer? _debounce;

  List<Map<String, dynamic>> _results   = [];
  List<String>               _resultIds = [];
  Set<String>                _savedIds  = {};
  List<String>               _recentSearches = [];

  final List<String> _types = ['All', 'House', 'Apartment', 'Room'];

  @override
  void initState() {
    super.initState();
    _loadSaved();
    _loadRecentSearches();
    _search();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _cityCtrl.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _loadRecentSearches() async {
    final prefs = await SharedPreferences.getInstance();
    setState(
        () => _recentSearches = prefs.getStringList('recent_searches') ?? []);
  }

  Future<void> _saveRecentSearch(String query) async {
    if (query.trim().isEmpty) return;
    final prefs   = await SharedPreferences.getInstance();
    final updated = [query, ..._recentSearches.where((s) => s != query)];
    if (updated.length > 10) updated.removeLast();
    await prefs.setStringList('recent_searches', updated);
    setState(() => _recentSearches = updated);
  }

  void _clearRecentSearches() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('recent_searches');
    setState(() => _recentSearches = []);
  }

  Future<void> _loadSaved() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      final snap = await FirebaseFirestore.instance
          .collection('saved_properties')
          .where('tenantId', isEqualTo: uid)
          .get();
      if (mounted)
        setState(() {
          _savedIds = snap.docs
              .map((d) =>
                  (d.data() as Map<String, dynamic>?)?['propertyId']
                      ?.toString() ??
                  '')
              .where((id) => id.isNotEmpty)
              .toSet();
        });
    } catch (_) {}
  }

  Future<void> _toggleSave(String pid) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final ref = FirebaseFirestore.instance.collection('saved_properties');
    if (_savedIds.contains(pid)) {
      final q = await ref
          .where('tenantId', isEqualTo: uid)
          .where('propertyId', isEqualTo: pid)
          .get();
      for (var d in q.docs) await d.reference.delete();
      if (mounted) setState(() => _savedIds.remove(pid));
    } else {
      await ref.add({
        'tenantId'  : uid,
        'propertyId': pid,
        'savedAt'   : FieldValue.serverTimestamp(),
      });
      if (mounted) setState(() => _savedIds.add(pid));
    }
  }

  void _onSearchChanged(String value) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      setState(() => _searchQuery = value.toLowerCase());
      _search();
    });
  }

  Future<void> _search() async {
    setState(() => _isSearching = true);
    try {
      Query q = FirebaseFirestore.instance.collection('properties');
      if (_selectedType != 'All') q = q.where('type', isEqualTo: _selectedType);
      if (_selectedBeds > 0) q = q.where('bedrooms', isEqualTo: _selectedBeds);

      final snap    = await q.get();
      final results = <Map<String, dynamic>>[];
      final ids     = <String>[];

      for (var doc in snap.docs) {
        final data  = doc.data() as Map<String, dynamic>? ?? {};
        final price = int.tryParse(data['price']?.toString() ?? '0') ?? 0;
        if (price < _minPrice || price > _maxPrice) continue;
        if (_cityCtrl.text.trim().isNotEmpty) {
          final c = (data['city'] ?? '').toString().toLowerCase();
          if (!c.contains(_cityCtrl.text.trim().toLowerCase())) continue;
        }
        if (_searchQuery.isNotEmpty) {
          final t = (data['title'] ?? '').toString().toLowerCase();
          final a = (data['area']  ?? '').toString().toLowerCase();
          final c = (data['city']  ?? '').toString().toLowerCase();
          if (!t.contains(_searchQuery) &&
              !a.contains(_searchQuery) &&
              !c.contains(_searchQuery)) continue;
        }
        results.add(data);
        ids.add(doc.id);
      }

      if (mounted)
        setState(() {
          _results    = results;
          _resultIds  = ids;
          _isSearching = false;
        });
      if (_searchQuery.isNotEmpty && results.isNotEmpty)
        _saveRecentSearch(_searchQuery);
    } catch (e) {
      if (mounted) setState(() => _isSearching = false);
    }
  }

  void _reset() {
    setState(() {
      _searchCtrl.clear();
      _cityCtrl.clear();
      _searchQuery  = '';
      _selectedType = 'All';
      _minPrice     = 0;
      _maxPrice     = 200000;
      _selectedBeds = 0;
    });
    _search();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F3FF),
      appBar: AppBar(
        backgroundColor: _kPrimary,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text('Search',
            style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 18)),
        actions: [
          if (_selectedType != 'All' ||
              _minPrice != 0 ||
              _maxPrice != 200000 ||
              _selectedBeds != 0 ||
              _searchQuery.isNotEmpty)
            TextButton(
              onPressed: _reset,
              child: const Text('Reset',
                  style: TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w600)),
            ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: _kLightGrey,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _kBorder),
                  ),
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: _onSearchChanged,
                    onSubmitted: (_) => _search(),
                    style: const TextStyle(fontSize: 14),
                    decoration: InputDecoration(
                      hintText: 'Search by title, area, city…',
                      hintStyle: TextStyle(color: _kGrey, fontSize: 14),
                      prefixIcon: const Icon(Icons.search_rounded,
                          color: _kPrimary, size: 20),
                      suffixIcon: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_searchCtrl.text.isNotEmpty)
                            IconButton(
                              icon: const Icon(Icons.clear,
                                  color: _kGrey, size: 18),
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() => _searchQuery = '');
                                _search();
                              },
                            ),
                          GestureDetector(
                            onTap: () =>
                                setState(() => _showFilters = !_showFilters),
                            child: Container(
                              margin: const EdgeInsets.only(right: 6),
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: _showFilters ? _kPrimary : Colors.white,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: _kBorder),
                              ),
                              child: Icon(Icons.tune_rounded,
                                  color: _showFilters
                                      ? Colors.white
                                      : _kDark,
                                  size: 18),
                            ),
                          ),
                        ],
                      ),
                      border: InputBorder.none,
                      contentPadding:
                          const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
                AnimatedCrossFade(
                  firstChild: const SizedBox.shrink(),
                  secondChild: _buildFilterPanel(),
                  crossFadeState: _showFilters
                      ? CrossFadeState.showSecond
                      : CrossFadeState.showFirst,
                  duration: const Duration(milliseconds: 300),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: _kBorder),
          if (_recentSearches.isNotEmpty &&
              !_showFilters &&
              _searchQuery.isEmpty)
            _buildRecentSearches(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: Row(children: [
              Text(
                _isSearching
                    ? 'Searching…'
                    : '${_results.length} place${_results.length == 1 ? '' : 's'} found',
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _kDark),
              ),
            ]),
          ),
          Expanded(
            child: _isSearching
                ? const Center(
                    child: CircularProgressIndicator(
                        color: _kPrimary, strokeWidth: 2))
                : _results.isEmpty
                    ? _buildEmpty()
                    : ListView.builder(
                        padding:
                            const EdgeInsets.fromLTRB(16, 8, 16, 24),
                        itemCount: _results.length,
                        itemBuilder: (_, i) => _SearchCard(
                          data      : _results[i],
                          propertyId: _resultIds[i],
                          isSaved   : _savedIds.contains(_resultIds[i]),
                          onToggleSave: () => _toggleSave(_resultIds[i]),
                        ),
                      ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: _kBorder)),
        ),
        child: ElevatedButton(
          onPressed: _isSearching ? null : _search,
          style: ElevatedButton.styleFrom(
            backgroundColor: _kPrimary,
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
            elevation: 0,
          ),
          child: const Text('Search',
              style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: Colors.white)),
        ),
      ),
    );
  }

  Widget _buildRecentSearches() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Recent searches',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: _kDark)),
              TextButton(
                onPressed: _clearRecentSearches,
                style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 30)),
                child: const Text('Clear all',
                    style: TextStyle(fontSize: 12, color: _kGrey)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _recentSearches
                .map((search) => GestureDetector(
                      onTap: () {
                        setState(() {
                          _searchQuery    = search;
                          _searchCtrl.text = search;
                        });
                        _search();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: _kLightGrey,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: _kBorder),
                        ),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.history_rounded,
                              size: 14, color: _kGrey),
                          const SizedBox(width: 6),
                          Text(search,
                              style: const TextStyle(
                                  fontSize: 12,
                                  color: _kDark,
                                  fontWeight: FontWeight.w500)),
                        ]),
                      ),
                    ))
                .toList(),
          ),
          const SizedBox(height: 8),
          const Divider(height: 1, color: _kBorder),
        ],
      ),
    );
  }

  Widget _buildFilterPanel() {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _kBorder),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 12,
              offset: const Offset(0, 4))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('City',
              style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: _kDark)),
          const SizedBox(height: 8),
          TextField(
            controller: _cityCtrl,
            onChanged: (_) => _search(),
            decoration: InputDecoration(
              hintText: 'e.g. Islamabad, Rawalpindi',
              hintStyle: TextStyle(fontSize: 12, color: _kGrey),
              prefixIcon: const Icon(Icons.location_city_outlined,
                  color: _kPrimary, size: 18),
              filled: true,
              fillColor: _kLightGrey,
              contentPadding:
                  const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: _kBorder)),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: _kBorder)),
              focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: _kPrimary)),
            ),
          ),
          const SizedBox(height: 16),
          const Text('Property Type',
              style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: _kDark)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _types.map((t) {
              final sel = _selectedType == t;
              return GestureDetector(
                onTap: () {
                  setState(() => _selectedType = t);
                  _search();
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(
                    color: sel ? _kPrimary : Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                        color: sel ? _kPrimary : _kBorder),
                  ),
                  child: Text(t,
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: sel ? Colors.white : _kGrey)),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Price Range',
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: _kDark)),
              Text(
                  'Rs. ${_minPrice ~/ 1000}k – Rs. ${_maxPrice ~/ 1000}k',
                  style: const TextStyle(
                      fontSize: 12,
                      color: _kPrimary,
                      fontWeight: FontWeight.w600)),
            ],
          ),
          RangeSlider(
            values: RangeValues(
                _minPrice.toDouble(), _maxPrice.toDouble()),
            min: 0,
            max: 200000,
            divisions: 40,
            activeColor: _kPrimary,
            inactiveColor: _kBorder,
            labels: RangeLabels(
                'Rs.${_minPrice ~/ 1000}k',
                'Rs.${_maxPrice ~/ 1000}k'),
            onChanged: (v) {
              setState(() {
                _minPrice = v.start.toInt();
                _maxPrice = v.end.toInt();
              });
              _search();
            },
          ),
          const SizedBox(height: 8),
          const Text('Bedrooms',
              style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: _kDark)),
          const SizedBox(height: 8),
          Row(
            children: [0, 1, 2, 3, 4, 5].map((n) {
              final sel = _selectedBeds == n;
              return GestureDetector(
                onTap: () {
                  setState(() => _selectedBeds = n);
                  _search();
                },
                child: Container(
                  margin: const EdgeInsets.only(right: 8),
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: sel ? _kPrimary : Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border:
                        Border.all(color: sel ? _kPrimary : _kBorder),
                  ),
                  child: Center(
                      child: Text(n == 0 ? 'Any' : '$n',
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color:
                                  sel ? Colors.white : _kGrey))),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty() => Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.search_off_rounded,
                size: 64, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            const Text('No places found',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: _kDark)),
            const SizedBox(height: 6),
            Text('Try adjusting your filters',
                style: TextStyle(color: _kGrey, fontSize: 13)),
            const SizedBox(height: 20),
            TextButton(
                onPressed: _reset,
                child: const Text('Clear all filters',
                    style: TextStyle(
                        color: _kPrimary,
                        fontWeight: FontWeight.w600))),
          ],
        ),
      );
}

// =============================================================================
//  SEARCH RESULT CARD  — updated badge
// =============================================================================
class _SearchCard extends StatelessWidget {
  final Map<String, dynamic> data;
  final String      propertyId;
  final bool        isSaved;
  final VoidCallback onToggleSave;

  const _SearchCard({
    required this.data,
    required this.propertyId,
    required this.isSaved,
    required this.onToggleSave,
  });

  Future<void> _openMaps(double lat, double lng) async {
    final url = Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=$lat,$lng');
    if (await canLaunchUrl(url))
      await launchUrl(url, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final images = List<String>.from(data['images'] ?? []);
    final img    = images.isNotEmpty ? images[0] : '';
    final double? lat = data['latitude']  != null
        ? (data['latitude']  as num).toDouble() : null;
    final double? lng = data['longitude'] != null
        ? (data['longitude'] as num).toDouble() : null;
    final hasLoc = lat != null && lng != null;
    final area   = data['area'] ?? '';
    final city   = data['city'] ?? '';
    final loc    = [area, city].where((s) => s.isNotEmpty).join(', ');

    // ── 3-state status ──
    final sLabel       = _statusLabel(data);
    final sColor       = _statusColor(data);
    final sBgColor     = _statusBgColor(data);
    final sBorderColor = _statusBorderColor(data);

    return GestureDetector(
      onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) =>
                  PropertyDetailScreen(data: data, propertyId: propertyId))),
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _kBorder),
          boxShadow: [
            BoxShadow(
                color: _kPrimary.withOpacity(0.05),
                blurRadius: 8,
                offset: const Offset(0, 2))
          ],
        ),
        child: Row(
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.only(
                      topLeft   : Radius.circular(16),
                      bottomLeft: Radius.circular(16)),
                  child: img.isNotEmpty
                      ? Image.network(img,
                          width: 110,
                          height: 120,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => _thumb())
                      : _thumb(),
                ),
                Positioned(
                    top: 6, right: 6,
                    child: GestureDetector(
                        onTap: onToggleSave,
                        child: Icon(
                          isSaved
                              ? Icons.bookmark_rounded
                              : Icons.bookmark_border_rounded,
                          color: isSaved ? _kPrimary : Colors.white,
                          size: 20,
                          shadows: [
                            Shadow(
                                color: Colors.black.withOpacity(0.4),
                                blurRadius: 4)
                          ],
                        ))),
              ],
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(data['title'] ?? 'Property',
                        style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: _kDark),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 4),
                    if (loc.isNotEmpty)
                      Row(children: [
                        Icon(Icons.location_on_outlined,
                            size: 12,
                            color: hasLoc ? _kPrimary : _kGrey),
                        const SizedBox(width: 2),
                        Expanded(
                            child: Text(loc,
                                style: TextStyle(
                                    fontSize: 11,
                                    color: hasLoc ? _kPrimary : _kGrey),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis)),
                      ]),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        // Type badge
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                              color: _kLightGrey,
                              borderRadius: BorderRadius.circular(6)),
                          child: Text(data['type'] ?? '',
                              style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: _kPrimary)),
                        ),
                        const SizedBox(width: 6),
                        // ── 3-state status badge ──
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: sBgColor,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: sBorderColor),
                          ),
                          child: Text(
                            sLabel,
                            style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: sColor),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Rs. ${data['price'] ?? '0'}/mo',
                            style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: _kPrimary)),
                        if (hasLoc)
                          GestureDetector(
                              onTap: () => _openMaps(lat!, lng!),
                              child: const Icon(Icons.map_outlined,
                                  color: _kPrimary, size: 18)),
                      ],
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

  Widget _thumb() => Container(
      width: 110,
      height: 120,
      color: _kLightGrey,
      child: Center(
          child: Icon(Icons.home_rounded,
              size: 36, color: _kPrimary.withOpacity(0.3))));
}

// =============================================================================
//  PROPERTY DETAIL SCREEN  — updated badge
// =============================================================================
class PropertyDetailScreen extends StatefulWidget {
  final Map<String, dynamic> data;
  final String propertyId;
  const PropertyDetailScreen(
      {Key? key, required this.data, required this.propertyId})
      : super(key: key);

  @override
  State<PropertyDetailScreen> createState() =>
      _PropertyDetailScreenState();
}

class _PropertyDetailScreenState extends State<PropertyDetailScreen>
    with SingleTickerProviderStateMixin {
  int  _imgIndex     = 0;
  bool _isSaved      = false;
  bool _checkingSaved = true;
  late TabController _tabCtrl;
  final PageController _pageCtrl = PageController();

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 3, vsync: this);
    _checkSaved();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _pageCtrl.dispose();
    super.dispose();
  }

  Future<void> _checkSaved() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final snap = await FirebaseFirestore.instance
        .collection('saved_properties')
        .where('tenantId',   isEqualTo: uid)
        .where('propertyId', isEqualTo: widget.propertyId)
        .get();
    if (mounted)
      setState(() {
        _isSaved       = snap.docs.isNotEmpty;
        _checkingSaved = false;
      });
  }

  Future<void> _toggleSave() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final ref = FirebaseFirestore.instance.collection('saved_properties');
    if (_isSaved) {
      final q = await ref
          .where('tenantId',   isEqualTo: uid)
          .where('propertyId', isEqualTo: widget.propertyId)
          .get();
      for (var d in q.docs) await d.reference.delete();
      if (mounted) {
        setState(() => _isSaved = false);
        _snack('Removed from saved', Colors.orange);
      }
    } else {
      await ref.add({
        'tenantId'  : uid,
        'propertyId': widget.propertyId,
        'savedAt'   : FieldValue.serverTimestamp(),
      });
      if (mounted) {
        setState(() => _isSaved = true);
        _snack('Saved!', Colors.green);
      }
    }
  }

  void _snack(String msg, Color c) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(msg),
          backgroundColor: c,
          duration: const Duration(seconds: 1)));

  Future<void> _openMaps(double lat, double lng) async {
    final url = Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=$lat,$lng');
    if (await canLaunchUrl(url))
      await launchUrl(url, mode: LaunchMode.externalApplication);
  }

  void _openChat() => Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => TenantChatScreen(
              landlordId   : widget.data['landlordId'] ?? '',
              propertyId   : widget.propertyId,
              propertyTitle: widget.data['title'] ?? 'Property')));

  @override
  Widget build(BuildContext context) {
    final images     = List<String>.from(widget.data['images'] ?? []);
    final landlordId = widget.data['landlordId'] ?? '';
    final double? lat = widget.data['latitude']  != null
        ? (widget.data['latitude']  as num).toDouble() : null;
    final double? lng = widget.data['longitude'] != null
        ? (widget.data['longitude'] as num).toDouble() : null;
    final hasLoc = lat != null && lng != null;

    // ── 3-state status ──
    final sLabel       = _statusLabel(widget.data);
    final sColor       = _statusColor(widget.data);
    final sBgColor     = _statusBgColor(widget.data);
    final sBorderColor = _statusBorderColor(widget.data);
    final sIcon        = _statusIcon(widget.data);

    return Scaffold(
      backgroundColor: Colors.white,
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 80),
        child: FloatingActionButton(
          heroTag       : 'chat_fab',
          backgroundColor: _kPrimary,
          elevation     : 4,
          onPressed     : _openChat,
          tooltip       : 'Message host',
          child         : const Icon(Icons.chat_bubble_rounded,
              color: Colors.white, size: 22),
        ),
      ),
      floatingActionButtonLocation:
          FloatingActionButtonLocation.startDocked,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 300,
            pinned         : true,
            backgroundColor: _kPrimary,
            iconTheme      : const IconThemeData(color: Colors.white),
            systemOverlayStyle: SystemUiOverlayStyle.light,
            actions: [
              _checkingSaved
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 2)))
                  : IconButton(
                      onPressed: _toggleSave,
                      icon: Icon(
                          _isSaved
                              ? Icons.bookmark_rounded
                              : Icons.bookmark_border_rounded,
                          color: Colors.white,
                          size: 26)),
              IconButton(
                  icon: const Icon(Icons.share_outlined,
                      color: Colors.white),
                  onPressed: () {}),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                children: [
                  images.isNotEmpty
                      ? PageView.builder(
                          controller: _pageCtrl,
                          itemCount : images.length,
                          onPageChanged: (i) =>
                              setState(() => _imgIndex = i),
                          itemBuilder: (_, i) => Image.network(
                              images[i],
                              fit: BoxFit.cover,
                              width: double.infinity,
                              errorBuilder: (_, __, ___) =>
                                  _imgPlaceholder()))
                      : _imgPlaceholder(),
                  Positioned.fill(
                      child: Container(
                    decoration: const BoxDecoration(
                        gradient: LinearGradient(
                      begin : Alignment.topCenter,
                      end   : Alignment.bottomCenter,
                      colors: [
                        Color(0x66000000),
                        Colors.transparent,
                        Colors.transparent
                      ],
                      stops: [0.0, 0.4, 1.0],
                    )),
                  )),
                  if (images.length > 1)
                    Positioned(
                        bottom: 16,
                        left  : 0,
                        right : 0,
                        child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: List.generate(
                                images.length,
                                (i) => AnimatedContainer(
                                      duration: const Duration(
                                          milliseconds: 200),
                                      margin: const EdgeInsets.symmetric(
                                          horizontal: 3),
                                      width : _imgIndex == i ? 20 : 7,
                                      height: 7,
                                      decoration: BoxDecoration(
                                          color: _imgIndex == i
                                              ? Colors.white
                                              : Colors.white
                                                  .withOpacity(0.5),
                                          borderRadius:
                                              BorderRadius.circular(4)),
                                    )))),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding:
                      const EdgeInsets.fromLTRB(20, 20, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                              child: Text(
                                  widget.data['title'] ?? 'Property',
                                  style: const TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.bold,
                                      color: _kDark))),
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              // Type badge
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 5),
                                decoration: BoxDecoration(
                                    color: _kLightGrey,
                                    borderRadius:
                                        BorderRadius.circular(8),
                                    border:
                                        Border.all(color: _kBorder)),
                                child: Text(
                                    widget.data['type'] ?? '',
                                    style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: _kPrimary)),
                              ),
                              const SizedBox(height: 6),
                              // ── 3-state status badge ──
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color       : sBgColor,
                                  borderRadius: BorderRadius.circular(8),
                                  border      : Border.all(color: sBorderColor),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(sIcon, color: sColor, size: 13),
                                    const SizedBox(width: 4),
                                    Text(
                                      sLabel,
                                      style: TextStyle(
                                          color      : sColor,
                                          fontSize   : 11,
                                          fontWeight : FontWeight.w700),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      GestureDetector(
                        onTap: hasLoc
                            ? () => _openMaps(lat!, lng!)
                            : null,
                        child: Row(children: [
                          Icon(Icons.location_on_outlined,
                              color: hasLoc ? _kPrimary : _kGrey,
                              size: 16),
                          const SizedBox(width: 4),
                          Expanded(
                              child: Text(
                            widget.data['location'] ??
                                '${widget.data['area'] ?? ''}, ${widget.data['city'] ?? ''}',
                            style: TextStyle(
                                fontSize  : 13,
                                color     : hasLoc ? _kPrimary : _kGrey,
                                decoration: hasLoc
                                    ? TextDecoration.underline
                                    : null,
                                fontWeight: FontWeight.w500),
                          )),
                          if (hasLoc)
                            const Icon(Icons.open_in_new,
                                color: _kPrimary, size: 13),
                        ]),
                      ),
                      const SizedBox(height: 16),
                      const Divider(color: _kBorder),
                      const SizedBox(height: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Monthly Rent',
                              style: TextStyle(
                                  fontSize: 12, color: _kGrey)),
                          const SizedBox(height: 2),
                          Text(
                              'Rs. ${widget.data['price'] ?? '0'}',
                              style: const TextStyle(
                                  fontSize   : 28,
                                  fontWeight : FontWeight.bold,
                                  color      : _kPrimary)),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(children: [
                        _FeatChip(
                            icon : Icons.bed_outlined,
                            label:
                                '${widget.data['bedrooms'] ?? 0} Beds'),
                        const SizedBox(width: 10),
                        _FeatChip(
                            icon : Icons.bathtub_outlined,
                            label:
                                '${widget.data['bathrooms'] ?? 0} Baths'),
                        const SizedBox(width: 10),
                        _FeatChip(
                            icon : Icons.square_foot_rounded,
                            label:
                                '${widget.data['area_sqft'] ?? 'N/A'} sqft'),
                      ]),
                      const SizedBox(height: 16),
                      const Divider(color: _kBorder),
                    ],
                  ),
                ),
                if (hasLoc) ...[
                  const Padding(
                    padding: EdgeInsets.fromLTRB(20, 16, 20, 0),
                    child: Text("Where you'll stay",
                        style: TextStyle(
                            fontSize   : 16,
                            fontWeight : FontWeight.bold,
                            color      : _kDark)),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 200,
                    child: FlutterMap(
                      options: MapOptions(
                        initialCenter: LatLng(lat!, lng!),
                        initialZoom  : 14,
                        interactionOptions: const InteractionOptions(
                            flags: InteractiveFlag.none),
                      ),
                      children: [
                        TileLayer(
                            urlTemplate:
                                'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                            userAgentPackageName: 'com.yourapp.name'),
                        MarkerLayer(markers: [
                          Marker(
                              point : LatLng(lat, lng),
                              width : 50,
                              height: 50,
                              child : const Icon(Icons.location_pin,
                                  color: _kPrimary, size: 42)),
                        ]),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: () => _openMaps(lat!, lng!),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 14),
                      decoration: BoxDecoration(
                          border: Border(
                              top: BorderSide(color: _kBorder))),
                      child: Row(children: [
                        const Icon(Icons.map_outlined,
                            color: _kPrimary, size: 18),
                        const SizedBox(width: 10),
                        const Expanded(
                            child: Text('Open in Google Maps',
                                style: TextStyle(
                                    fontSize  : 13,
                                    color     : _kPrimary,
                                    fontWeight: FontWeight.w600))),
                        const Icon(Icons.open_in_new,
                            color: _kPrimary, size: 14),
                      ]),
                    ),
                  ),
                  const Divider(color: _kBorder),
                ],
                Container(
                  color: Colors.white,
                  child: TabBar(
                    controller        : _tabCtrl,
                    labelColor        : _kPrimary,
                    unselectedLabelColor: _kGrey,
                    indicatorColor    : _kPrimary,
                    indicatorWeight   : 2,
                    labelStyle        : const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 13),
                    tabs: const [
                      Tab(text: 'Details'),
                      Tab(text: 'Host'),
                      Tab(text: 'Reviews'),
                    ],
                  ),
                ),
                SizedBox(
                  height: 420,
                  child: TabBarView(
                    controller: _tabCtrl,
                    children: [
                      _DetailsTab(data: widget.data),
                      _LandlordTab(
                          landlordId  : landlordId,
                          propertyId  : widget.propertyId,
                          propertyData: widget.data),
                      _ReviewsTab(propertyId: widget.propertyId),
                    ],
                  ),
                ),
                const SizedBox(height: 100),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: _kBorder)),
          boxShadow: [
            BoxShadow(
                color    : Colors.black.withOpacity(0.05),
                blurRadius: 10,
                offset   : const Offset(0, -3))
          ],
        ),
        child: ElevatedButton(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => BookingFormScreen(
                propertyId  : widget.propertyId,
                propertyData: widget.data,
              ),
            ),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.deepPurple,
            elevation       : 0,
            padding         : const EdgeInsets.symmetric(vertical: 16),
            shape           : RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
          ),
          child: const Text('Reserve',
              style: TextStyle(
                  fontSize  : 16,
                  fontWeight: FontWeight.bold,
                  color     : Colors.white)),
        ),
      ),
    );
  }

  Widget _imgPlaceholder() => Container(
      color: _kLightGrey,
      child: Center(
          child: Icon(Icons.home_rounded,
              size: 80, color: _kPrimary.withOpacity(0.3))));
}

class _FeatChip extends StatelessWidget {
  final IconData icon;
  final String   label;
  const _FeatChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
            color: _kLightGrey,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: _kBorder)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 15, color: _kPrimary),
          const SizedBox(width: 5),
          Text(label,
              style: const TextStyle(
                  fontSize  : 12,
                  fontWeight: FontWeight.w600,
                  color     : _kDark)),
        ]),
      );
}

// =============================================================================
//  DETAIL TABS
// =============================================================================
class _DetailsTab extends StatelessWidget {
  final Map<String, dynamic> data;
  const _DetailsTab({required this.data});

  @override
  Widget build(BuildContext context) {
    final amenities = List<String>.from(data['amenities'] ?? []);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('About this place',
              style: TextStyle(
                  fontSize  : 15,
                  fontWeight: FontWeight.bold,
                  color     : _kDark)),
          const SizedBox(height: 8),
          Text(data['description'] ?? 'No description provided.',
              style: const TextStyle(
                  fontSize: 13, color: _kGrey, height: 1.7)),
          if (amenities.isNotEmpty) ...[
            const SizedBox(height: 20),
            const Text('What this place offers',
                style: TextStyle(
                    fontSize  : 15,
                    fontWeight: FontWeight.bold,
                    color     : _kDark)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: amenities
                  .map((a) => Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                            color       : _kLightGrey,
                            borderRadius: BorderRadius.circular(8),
                            border      : Border.all(color: _kBorder)),
                        child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.check_rounded,
                                  color: _kPrimary, size: 14),
                              const SizedBox(width: 6),
                              Text(a,
                                  style: const TextStyle(
                                      fontSize  : 12,
                                      fontWeight: FontWeight.w500,
                                      color     : _kDark)),
                            ]),
                      ))
                  .toList(),
            ),
          ],
          const SizedBox(height: 20),
          const Text('Property details',
              style: TextStyle(
                  fontSize  : 15,
                  fontWeight: FontWeight.bold,
                  color     : _kDark)),
          const SizedBox(height: 12),
          _DRow(label: 'Type',      value: data['type']       ?? 'N/A'),
          _DRow(label: 'Bedrooms',  value: '${data['bedrooms']  ?? 0}'),
          _DRow(label: 'Bathrooms', value: '${data['bathrooms'] ?? 0}'),
          _DRow(label: 'Area',      value: '${data['area_sqft'] ?? 'N/A'} sqft'),
          _DRow(label: 'Floor',     value: data['floor']        ?? 'N/A'),
          _DRow(
              label: 'Furnished',
              value: data['isFurnished'] == true ? 'Yes' : 'No'),
          _DRow(
              label: 'Parking',
              value: data['hasParking'] == true ? 'Yes' : 'No'),
          // ── 3-state status in details tab ──
          _DRow(
            label: 'Status',
            value: _statusLabel(data),
          ),
        ],
      ),
    );
  }
}

class _DRow extends StatelessWidget {
  final String label, value;
  const _DRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label,
                style: const TextStyle(fontSize: 13, color: _kGrey)),
            Text(value,
                style: const TextStyle(
                    fontSize  : 13,
                    fontWeight: FontWeight.w600,
                    color     : _kDark)),
          ],
        ),
      );
}

class _LandlordTab extends StatelessWidget {
  final String landlordId, propertyId;
  final Map<String, dynamic> propertyData;
  const _LandlordTab(
      {required this.landlordId,
      required this.propertyId,
      required this.propertyData});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<DocumentSnapshot>(
      future: FirebaseFirestore.instance
          .collection('users')
          .doc(landlordId)
          .get(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting)
          return const Center(
              child:
                  CircularProgressIndicator(color: _kPrimary));
        final ld    = snapshot.data?.data() as Map<String, dynamic>? ?? {};
        final name  = ld['name']         ?? 'Host';
        final image = ld['profileImage'] ?? '';
        final phone = ld['phone']        ?? 'N/A';
        final email = ld['email']        ?? 'N/A';

        return SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Row(children: [
                CircleAvatar(
                  radius: 36,
                  backgroundColor: _kLightGrey,
                  backgroundImage:
                      image.isNotEmpty ? NetworkImage(image) : null,
                  child: image.isEmpty
                      ? Icon(Icons.person_rounded,
                          color: _kPrimary, size: 36)
                      : null,
                ),
                const SizedBox(width: 14),
                Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name,
                          style: const TextStyle(
                              fontSize  : 18,
                              fontWeight: FontWeight.bold,
                              color     : _kDark)),
                      const SizedBox(height: 2),
                      const Text('Property Host',
                          style:
                              TextStyle(color: _kGrey, fontSize: 13)),
                    ]),
              ]),
              const SizedBox(height: 20),
              _CInfoRow(
                  icon : Icons.phone_outlined,
                  label: 'Phone',
                  value: phone),
              const SizedBox(height: 10),
              _CInfoRow(
                  icon : Icons.email_outlined,
                  label: 'Email',
                  value: email),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => TenantChatScreen(
                              landlordId   : landlordId,
                              propertyId   : propertyId,
                              propertyTitle:
                                  propertyData['title'] ?? 'Property'))),
                  icon: const Icon(
                      Icons.chat_bubble_outline_rounded,
                      color: _kPrimary,
                      size: 18),
                  label: const Text('Message host',
                      style: TextStyle(
                          color     : _kPrimary,
                          fontWeight: FontWeight.w600)),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    side   : const BorderSide(color: _kPrimary),
                    shape  : RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _CInfoRow extends StatelessWidget {
  final IconData icon;
  final String   label, value;
  const _CInfoRow(
      {required this.icon,
      required this.label,
      required this.value});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color       : _kLightGrey,
            borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Icon(icon, color: _kPrimary, size: 18),
          const SizedBox(width: 12),
          Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(
                        fontSize: 11, color: _kGrey)),
                Text(value,
                    style: const TextStyle(
                        fontSize  : 13,
                        fontWeight: FontWeight.w600,
                        color     : _kDark)),
              ]),
        ]),
      );
}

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
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting)
          return const Center(
              child:
                  CircularProgressIndicator(color: _kPrimary));
        if (!snap.hasData || snap.data!.docs.isEmpty)
          return const Center(
              child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                Icon(Icons.star_border_rounded,
                    size: 52, color: _kGrey),
                SizedBox(height: 10),
                Text('No reviews yet',
                    style:
                        TextStyle(color: _kGrey, fontSize: 14)),
              ]));

        final docs  = snap.data!.docs;
        double total = 0;
        for (var d in docs) {
          final data = d.data() as Map<String, dynamic>? ?? {};
          total +=
              double.tryParse(data['rating']?.toString() ?? '0') ?? 0;
        }
        final avg =
            docs.isNotEmpty ? total / docs.length : 0.0;

        return Column(children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.star_rounded,
                      color: _kPrimary, size: 28),
                  const SizedBox(width: 8),
                  Text(avg.toStringAsFixed(2),
                      style: const TextStyle(
                          fontSize  : 26,
                          fontWeight: FontWeight.bold,
                          color     : _kDark)),
                  const SizedBox(width: 12),
                  Text(
                      '· ${docs.length} ${docs.length == 1 ? 'review' : 'reviews'}',
                      style: const TextStyle(
                          fontSize: 14, color: _kGrey)),
                ]),
          ),
          const Divider(color: _kBorder),
          Expanded(
            child: ListView.builder(
              padding   : const EdgeInsets.all(16),
              itemCount : docs.length,
              itemBuilder: (_, i) {
                final data = docs[i].data() as Map<String, dynamic>? ?? {};
                final rating = double.tryParse(
                        data['rating']?.toString() ?? '0') ?? 0;
                final ts = data['createdAt'];
                String date = '';
                if (ts != null && ts is Timestamp) {
                  final dt = ts.toDate();
                  date = '${dt.day}/${dt.month}/${dt.year}';
                }
                return Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      children: [
                        Row(
                            mainAxisAlignment:
                                MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                  data['tenantName'] ?? 'Guest',
                                  style: const TextStyle(
                                      fontSize  : 13,
                                      fontWeight: FontWeight.bold,
                                      color     : _kDark)),
                              Text(date,
                                  style: const TextStyle(
                                      fontSize: 12,
                                      color   : _kGrey)),
                            ]),
                        const SizedBox(height: 4),
                        Row(
                            children: List.generate(
                                5,
                                (j) => Icon(
                                    j < rating.round()
                                        ? Icons.star_rounded
                                        : Icons.star_outline_rounded,
                                    color: _kPrimary,
                                    size: 14))),
                        const SizedBox(height: 6),
                        Text(data['review'] ?? '',
                            style: const TextStyle(
                                fontSize: 13,
                                color   : _kGrey,
                                height  : 1.5)),
                        const SizedBox(height: 14),
                        const Divider(color: _kBorder),
                      ]),
                );
              },
            ),
          ),
        ]);
      },
    );
  }
}