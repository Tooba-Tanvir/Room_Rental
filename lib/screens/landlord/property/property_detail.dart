//landlord/property/property detailll
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import 'edit_property.dart';

class PropertyDetailScreen extends StatefulWidget {
  final String propertyId;

  const PropertyDetailScreen({
    Key? key,
    required this.propertyId,
  }) : super(key: key);

  @override
  State<PropertyDetailScreen> createState() => _PropertyDetailScreenState();
}

class _PropertyDetailScreenState extends State<PropertyDetailScreen> {
  int _currentImageIndex = 0;
  final PageController _pageController = PageController();

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'available':
        return Colors.green;
      
      default:
        return Colors.grey;
    }
  }

  // ---- Open Google Maps ----
  Future<void> _openGoogleMaps(double lat, double lng) async {
    final Uri googleMapsUrl = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=$lat,$lng',
    );
    if (await canLaunchUrl(googleMapsUrl)) {
      await launchUrl(googleMapsUrl, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not open Google Maps'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      body: FutureBuilder<DocumentSnapshot>(
        future: FirebaseFirestore.instance
            .collection('properties')
            .doc(widget.propertyId)
            .get(),
        builder: (context, snapshot) {

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator(color: Colors.deepPurple)),
            );
          }

          if (snapshot.hasError || !snapshot.hasData || !snapshot.data!.exists) {
            return Scaffold(
              appBar: AppBar(backgroundColor: Colors.deepPurple, foregroundColor: Colors.white),
              body: const Center(child: Text('Property not found')),
            );
          }

          final data = snapshot.data!.data() as Map<String, dynamic>;
          final images = List<String>.from(data['images'] ?? []);
          final title = data['title'] ?? 'No Title';
          final description = data['description'] ?? '';
          final price = data['price'] ?? '0';
          final location = data['location'] ?? '';
          final type = data['type'] ?? 'Room';
          final status = data['status'] ?? 'Available';
          final rooms = data['rooms'] ?? '0';
          final bathrooms = data['bathrooms'] ?? '0';
          final floor = data['floor'] ?? '0';
          final area = data['area'] ?? '0';
          final furnishing = data['furnishing'] ?? '';
          final genderPref = data['genderPreference'] ?? 'Any';
          final tenantType = data['tenantType'] ?? 'Any';
          final facilities = List<String>.from(data['facilities'] ?? []);
          final lifestyle = List<String>.from(data['lifestyle'] ?? []);
          final rules = data['rules'] ?? '';
          final availableFrom = data['availableFrom'] != null
              ? (data['availableFrom'] as Timestamp).toDate()
              : null;
          final createdAt = data['createdAt'] != null
              ? (data['createdAt'] as Timestamp).toDate()
              : DateTime.now();

          // ---- Location coordinates ----
          final double? lat = data['latitude'] != null
              ? (data['latitude'] as num).toDouble()
              : null;
          final double? lng = data['longitude'] != null
              ? (data['longitude'] as num).toDouble()
              : null;
          final bool hasLocation = lat != null && lng != null;

          return CustomScrollView(
            slivers: [

              // =====================
              // App Bar with Images
              // =====================
              SliverAppBar(
                expandedHeight: 300,
                pinned: true,
                backgroundColor: Colors.deepPurple,
                foregroundColor: Colors.white,
                actions: [
                  IconButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => EditPropertyScreen(
                            propertyId: widget.propertyId,
                            propertyData: data,
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.edit_outlined),
                    tooltip: 'Edit Property',
                  ),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  background: Stack(
                    children: [
                      images.isNotEmpty
                          ? PageView.builder(
                              controller: _pageController,
                              itemCount: images.length,
                              onPageChanged: (index) =>
                                  setState(() => _currentImageIndex = index),
                              itemBuilder: (context, index) {
                                return Image.network(images[index],
                                    fit: BoxFit.cover, width: double.infinity);
                              },
                            )
                          : Container(
                              color: Colors.deepPurple.shade100,
                              child: const Icon(Icons.home, size: 80, color: Colors.deepPurple),
                            ),

                      if (images.length > 1)
                        Positioned(
                          bottom: 16, right: 16,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: Colors.black54,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              '${_currentImageIndex + 1}/${images.length}',
                              style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),

                      if (images.length > 1)
                        Positioned(
                          bottom: 16, left: 0, right: 0,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: List.generate(
                              images.length,
                              (index) => Container(
                                margin: const EdgeInsets.symmetric(horizontal: 3),
                                width: _currentImageIndex == index ? 16 : 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: _currentImageIndex == index ? Colors.white : Colors.white54,
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                            ),
                          ),
                        ),

                      Positioned(
                        top: 100, left: 16,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: _getStatusColor(status),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(status,
                              style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // =====================
              // Content
              // =====================
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [

                      // ---- Title and Price ----
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(title,
                                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    const Icon(Icons.location_on_outlined, size: 14, color: Colors.grey),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(location,
                                          style: const TextStyle(fontSize: 13, color: Colors.grey)),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text('Rs. $price',
                                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.deepPurple)),
                              const Text('/ month', style: TextStyle(fontSize: 12, color: Colors.grey)),
                            ],
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),

                      // ---- Quick Info Row ----
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: [BoxShadow(color: Colors.grey.shade200, blurRadius: 6, offset: const Offset(0, 3))],
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _QuickInfoTile(icon: Icons.category_outlined, label: 'Type', value: type),
                            _Divider(),
                            _QuickInfoTile(icon: Icons.bed_outlined, label: 'Rooms', value: rooms),
                            _Divider(),
                            _QuickInfoTile(icon: Icons.bathtub_outlined, label: 'Baths', value: bathrooms),
                            _Divider(),
                            _QuickInfoTile(icon: Icons.layers_outlined, label: 'Floor', value: floor),
                            _Divider(),
                            _QuickInfoTile(icon: Icons.square_foot_outlined, label: 'Area', value: '$area sqft'),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      // =====================
                      // LOCATION MAP SECTION
                      // =====================
                      _SectionTitle(title: 'Location'),
                      const SizedBox(height: 8),

                      if (hasLocation) ...[
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: [BoxShadow(color: Colors.grey.shade200, blurRadius: 6, offset: const Offset(0, 3))],
                          ),
                          child: Column(
                            children: [
                              // Mini Map
                              ClipRRect(
                                borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                                child: SizedBox(
                                  height: 180,
                                  child: FlutterMap(
                                    options: MapOptions(
                                      initialCenter: LatLng(lat!, lng!),
                                      initialZoom: 14,
                                      interactionOptions: const InteractionOptions(
                                        flags: InteractiveFlag.none,
                                      ),
                                    ),
                                    children: [
                                      TileLayer(
                                        urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                        userAgentPackageName: 'com.yourapp.name',
                                      ),
                                      MarkerLayer(
                                        markers: [
                                          Marker(
                                            point: LatLng(lat, lng),
                                            width: 50,
                                            height: 50,
                                            child: const Icon(Icons.location_pin, color: Colors.deepPurple, size: 42),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),

                              // Google Maps Hyperlink Button
                              GestureDetector(
                                onTap: () => _openGoogleMaps(lat, lng),
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                                  decoration: const BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.vertical(bottom: Radius.circular(14)),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(6),
                                        decoration: BoxDecoration(
                                          color: Colors.deepPurple.withOpacity(0.1),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: const Icon(Icons.location_on, color: Colors.deepPurple, size: 18),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(location.isNotEmpty ? location : 'View on map',
                                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                                            const Text('Tap to open in Google Maps',
                                                style: TextStyle(fontSize: 11, color: Colors.deepPurple)),
                                          ],
                                        ),
                                      ),
                                      const Icon(Icons.open_in_new, color: Colors.deepPurple, size: 18),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ] else ...[
                        // No location set
                        _InfoCard(
                          child: Row(
                            children: [
                              const Icon(Icons.location_off_outlined, color: Colors.grey, size: 20),
                              const SizedBox(width: 10),
                              Text('No map location set for this property',
                                  style: TextStyle(fontSize: 13, color: Colors.grey.shade500)),
                            ],
                          ),
                        ),
                      ],

                      const SizedBox(height: 16),

                      // ---- Description ----
                      _SectionTitle(title: 'Description'),
                      const SizedBox(height: 8),
                      _InfoCard(
                        child: Text(description,
                            style: const TextStyle(fontSize: 14, color: Colors.black87, height: 1.6)),
                      ),

                      const SizedBox(height: 16),

                      // ---- Property Details ----
                      _SectionTitle(title: 'Property Details'),
                      const SizedBox(height: 8),
                      _InfoCard(
                        child: Column(
                          children: [
                            _DetailRow(icon: Icons.chair_outlined, label: 'Furnishing', value: furnishing),
                            const Divider(height: 20),
                            _DetailRow(icon: Icons.people_outline, label: 'Gender Preference', value: genderPref),
                            const Divider(height: 20),
                            _DetailRow(icon: Icons.person_outline, label: 'Preferred Tenant', value: tenantType),
                            if (availableFrom != null) ...[
                              const Divider(height: 20),
                              _DetailRow(
                                icon: Icons.calendar_today_outlined,
                                label: 'Available From',
                                value: '${availableFrom.day}/${availableFrom.month}/${availableFrom.year}',
                              ),
                            ],
                            const Divider(height: 20),
                            _DetailRow(
                              icon: Icons.access_time,
                              label: 'Listed On',
                              value: '${createdAt.day}/${createdAt.month}/${createdAt.year}',
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      // ---- Facilities ----
                      if (facilities.isNotEmpty) ...[
                        _SectionTitle(title: 'Facilities'),
                        const SizedBox(height: 8),
                        _InfoCard(
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: facilities
                                .map((f) => _ChipBadge(label: f, color: Colors.deepPurple))
                                .toList(),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],

                      // ---- Lifestyle ----
                      if (lifestyle.isNotEmpty) ...[
                        _SectionTitle(title: 'Lifestyle Preferences'),
                        const SizedBox(height: 8),
                        _InfoCard(
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: lifestyle
                                .map((item) => _ChipBadge(label: item, color: Colors.teal))
                                .toList(),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],

                      // ---- House Rules ----
                      if (rules.isNotEmpty) ...[
                        _SectionTitle(title: 'House Rules'),
                        const SizedBox(height: 8),
                        _InfoCard(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.rule_outlined, color: Colors.deepPurple, size: 18),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(rules,
                                    style: const TextStyle(fontSize: 14, color: Colors.black87, height: 1.6)),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],

                      // ---- Booking Stats ----
                      _SectionTitle(title: 'Booking Statistics'),
                      const SizedBox(height: 8),
                      StreamBuilder<QuerySnapshot>(
                        stream: FirebaseFirestore.instance
                            .collection('bookings')
                            .where('propertyId', isEqualTo: widget.propertyId)
                            .snapshots(),
                        builder: (context, bookSnap) {
                          final total = bookSnap.hasData ? bookSnap.data!.docs.length : 0;
                          final accepted = bookSnap.hasData
                              ? bookSnap.data!.docs
                                  .where((d) => (d.data() as Map)['status'] == 'Accepted')
                                  .length
                              : 0;
                          final pending = bookSnap.hasData
                              ? bookSnap.data!.docs
                                  .where((d) => (d.data() as Map)['status'] == 'Pending')
                                  .length
                              : 0;

                          return Row(
                            children: [
                              Expanded(child: _StatCard(label: 'Total Requests', value: '$total', color: Colors.deepPurple, icon: Icons.bookmark_outline)),
                              const SizedBox(width: 10),
                              Expanded(child: _StatCard(label: 'Accepted', value: '$accepted', color: Colors.green, icon: Icons.check_circle_outline)),
                              const SizedBox(width: 10),
                              Expanded(child: _StatCard(label: 'Pending', value: '$pending', color: Colors.orange, icon: Icons.pending_outlined)),
                            ],
                          );
                        },
                      ),

                      const SizedBox(height: 16),

                      // ---- Earnings ----
                      _SectionTitle(title: 'Earnings from Property'),
                      const SizedBox(height: 8),
                      StreamBuilder<QuerySnapshot>(
                        stream: FirebaseFirestore.instance
                            .collection('transactions')
                            .where('propertyId', isEqualTo: widget.propertyId)
                            .where('status', isEqualTo: 'Released')
                            .snapshots(),
                        builder: (context, txSnap) {
                          double total = 0;
                          if (txSnap.hasData) {
                            for (var doc in txSnap.data!.docs) {
                              final d = doc.data() as Map<String, dynamic>;
                              total += double.tryParse(d['amount'].toString()) ?? 0;
                            }
                          }
                          return _InfoCard(
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Colors.green.shade50,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Icon(Icons.account_balance_wallet_outlined, color: Colors.green, size: 24),
                                ),
                                const SizedBox(width: 14),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      total >= 1000
                                          ? 'Rs. ${(total / 1000).toStringAsFixed(1)}k'
                                          : 'Rs. ${total.toStringAsFixed(0)}',
                                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.green),
                                    ),
                                    const Text('Total earnings from this property',
                                        style: TextStyle(fontSize: 12, color: Colors.grey)),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),

                      const SizedBox(height: 16),

                      // ---- Reviews ----
                      _SectionTitle(title: 'Tenant Reviews'),
                      const SizedBox(height: 8),
                      StreamBuilder<QuerySnapshot>(
                        stream: FirebaseFirestore.instance
                            .collection('reviews')
                            .where('propertyId', isEqualTo: widget.propertyId)
                            .orderBy('createdAt', descending: true)
                            .limit(3)
                            .snapshots(),
                        builder: (context, revSnap) {
                          if (!revSnap.hasData || revSnap.data!.docs.isEmpty) {
                            return _InfoCard(
                              child: Center(
                                child: Text('No reviews yet',
                                    style: TextStyle(color: Colors.grey.shade400)),
                              ),
                            );
                          }
                          return Column(
                            children: revSnap.data!.docs.map((doc) {
                              final d = doc.data() as Map<String, dynamic>;
                              final rating = int.tryParse(d['rating'].toString()) ?? 0;
                              return _ReviewTile(data: d, rating: rating);
                            }).toList(),
                          );
                        },
                      ),

                      const SizedBox(height: 24),

                      // ---- Edit Button ----
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => EditPropertyScreen(
                                  propertyId: widget.propertyId,
                                  propertyData: data,
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.edit_outlined),
                          label: const Text('Edit Property',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.deepPurple,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),

                      const SizedBox(height: 30),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

// =====================
// Quick Info Tile
// =====================
class _QuickInfoTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _QuickInfoTile({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: Colors.deepPurple, size: 20),
        const SizedBox(height: 4),
        Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
        Text(label, style: TextStyle(fontSize: 10, color: Colors.grey.shade500)),
      ],
    );
  }
}

class _Divider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(height: 40, width: 1, color: Colors.grey.shade200);
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  const _SectionTitle({required this.title});

  @override
  Widget build(BuildContext context) {
    return Text(title,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87));
  }
}

class _InfoCard extends StatelessWidget {
  final Widget child;
  const _InfoCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [BoxShadow(color: Colors.grey.shade200, blurRadius: 6, offset: const Offset(0, 3))],
      ),
      child: child,
    );
  }
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _DetailRow({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.deepPurple),
        const SizedBox(width: 10),
        Text(label, style: TextStyle(fontSize: 13, color: Colors.grey.shade600, fontWeight: FontWeight.w500)),
        const Spacer(),
        Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.black87)),
      ],
    );
  }
}

class _ChipBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _ChipBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.4)),
      ),
      child: Text(label, style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w600)),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final IconData icon;

  const _StatCard({required this.label, required this.value, required this.color, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: Colors.grey.shade200, blurRadius: 6, offset: const Offset(0, 3))],
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 6),
          Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color)),
          Text(label, style: TextStyle(fontSize: 10, color: Colors.grey.shade500), textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

class _ReviewTile extends StatelessWidget {
  final Map<String, dynamic> data;
  final int rating;

  const _ReviewTile({required this.data, required this.rating});

  @override
  Widget build(BuildContext context) {
    final tenantName = data['tenantName'] ?? 'Anonymous';
    final tenantImage = data['tenantImage'] ?? '';
    final review = data['review'] ?? '';
    final createdAt = data['createdAt'] != null
        ? (data['createdAt'] as Timestamp).toDate()
        : DateTime.now();

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [BoxShadow(color: Colors.grey.shade200, blurRadius: 6, offset: const Offset(0, 3))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: Colors.deepPurple.shade100,
                backgroundImage: tenantImage.isNotEmpty ? NetworkImage(tenantImage) : null,
                child: tenantImage.isEmpty
                    ? const Icon(Icons.person, color: Colors.deepPurple, size: 18)
                    : null,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tenantName, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                    Row(
                      children: List.generate(5, (i) => Icon(
                        i < rating ? Icons.star : Icons.star_border,
                        color: Colors.amber, size: 14,
                      )),
                    ),
                  ],
                ),
              ),
              Text('${createdAt.day}/${createdAt.month}/${createdAt.year}',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade400)),
            ],
          ),
          if (review.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(review, style: const TextStyle(fontSize: 13, color: Colors.black87, height: 1.4)),
          ],
        ],
      ),
    );
  }
}