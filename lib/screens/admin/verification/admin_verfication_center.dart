// admin_verification_center_screen.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AdminVerificationCenterScreen extends StatefulWidget {
  const AdminVerificationCenterScreen({Key? key})
      : super(key: key);

  @override
  State<AdminVerificationCenterScreen> createState() =>
      _AdminVerificationCenterScreenState();
}

class _AdminVerificationCenterScreenState
    extends State<AdminVerificationCenterScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // ── Stats ──
  int _pendingLandlords = 0;
  int _pendingProperties = 0;
  int _verifiedLandlords = 0;
  int _verifiedProperties = 0;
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
    super.dispose();
  }

  // ✅ Load verification stats from Firestore
  Future<void> _loadStats() async {
    setState(() => _isLoadingStats = true);
    try {
      final results = await Future.wait([
        // Pending landlord verifications
        FirebaseFirestore.instance
            .collection('users')
            .where('role', isEqualTo: 'landlord')
            .where('verificationStatus', isEqualTo: 'pending')
            .get(),
        // Pending property verifications
        FirebaseFirestore.instance
            .collection('properties')
            .where('verificationStatus', isEqualTo: 'pending')
            .get(),
        // Verified landlords
        FirebaseFirestore.instance
            .collection('users')
            .where('role', isEqualTo: 'landlord')
            .where('verificationStatus', isEqualTo: 'verified')
            .get(),
        // Verified properties
        FirebaseFirestore.instance
            .collection('properties')
            .where('verificationStatus', isEqualTo: 'verified')
            .get(),
      ]);

      if (mounted) {
        setState(() {
          _pendingLandlords = results[0].docs.length;
          _pendingProperties = results[1].docs.length;
          _verifiedLandlords = results[2].docs.length;
          _verifiedProperties = results[3].docs.length;
          _isLoadingStats = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingStats = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: const Text(
          'Verification Center',
          style: TextStyle(
              color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.deepPurple,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
        actions: [
          IconButton(
            onPressed: _loadStats,
            icon: const Icon(Icons.refresh, color: Colors.white),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          labelStyle: const TextStyle(
              fontWeight: FontWeight.bold, fontSize: 12),
          tabs: [
            Tab(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Landlords'),
                  if (_pendingLandlords > 0) ...[
                    const SizedBox(width: 6),
                    _TabBadge(count: _pendingLandlords),
                  ],
                ],
              ),
            ),
            Tab(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Properties'),
                  if (_pendingProperties > 0) ...[
                    const SizedBox(width: 6),
                    _TabBadge(count: _pendingProperties),
                  ],
                ],
              ),
            ),
            const Tab(text: 'Verified'),
          ],
        ),
      ),
      body: Column(
        children: [
          // ══════════════════════════════
          //  STATS BANNER
          // ══════════════════════════════
          _isLoadingStats
              ? Container(
                  height: 80,
                  color: Colors.deepPurple,
                  child: const Center(
                    child: CircularProgressIndicator(
                        color: Colors.white),
                  ),
                )
              : Container(
                  color: Colors.deepPurple,
                  padding: const EdgeInsets.fromLTRB(
                      16, 0, 16, 16),
                  child: Row(
                    children: [
                      _StatBox(
                        label: 'Pending\nLandlords',
                        value: '$_pendingLandlords',
                        color: Colors.orange,
                      ),
                      const SizedBox(width: 8),
                      _StatBox(
                        label: 'Pending\nProperties',
                        value: '$_pendingProperties',
                        color: Colors.amber,
                      ),
                      const SizedBox(width: 8),
                      _StatBox(
                        label: 'Verified\nLandlords',
                        value: '$_verifiedLandlords',
                        color: Colors.green,
                      ),
                      const SizedBox(width: 8),
                      _StatBox(
                        label: 'Verified\nProperties',
                        value: '$_verifiedProperties',
                        color: Colors.teal,
                      ),
                    ],
                  ),
                ),

          // ══════════════════════════════
          //  TAB VIEWS
          // ══════════════════════════════
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                // Tab 1 — Landlord verification
                _LandlordVerificationList(
                    onAction: _loadStats),
                // Tab 2 — Property verification
                _PropertyVerificationList(
                    onAction: _loadStats),
                // Tab 3 — Verified summary
                _VerifiedTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════
//  TAB 1 — LANDLORD VERIFICATION LIST
// ══════════════════════════════════════════
class _LandlordVerificationList extends StatelessWidget {
  final VoidCallback onAction;
  const _LandlordVerificationList({required this.onAction});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .where('role', isEqualTo: 'landlord')
          .where('verificationStatus', isEqualTo: 'pending')
          .orderBy('createdAt', descending: false)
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
          return _buildEmpty(
            icon: Icons.verified_user_outlined,
            message: 'No pending landlord verifications.',
            subtitle:
                'All landlords have been reviewed.',
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: snapshot.data!.docs.length,
          itemBuilder: (context, index) {
            // ✅ Null-safe
            final data = snapshot.data!.docs[index].data()
                    as Map<String, dynamic>? ??
                {};
            final docId = snapshot.data!.docs[index].id;
            return _LandlordVerificationCard(
              data: data,
              docId: docId,
              onAction: onAction,
            );
          },
        );
      },
    );
  }
}

// ══════════════════════════════════════════
//  LANDLORD VERIFICATION CARD
// ══════════════════════════════════════════
class _LandlordVerificationCard extends StatelessWidget {
  final Map<String, dynamic> data;
  final String docId;
  final VoidCallback onAction;

  const _LandlordVerificationCard({
    required this.data,
    required this.docId,
    required this.onAction,
  });

  // ✅ Approve landlord
  Future<void> _approve(BuildContext context) async {
    await FirebaseFirestore.instance
        .collection('users')
        .doc(docId)
        .update({
      'verificationStatus': 'verified',
      'isVerified': true,
      'verifiedAt': FieldValue.serverTimestamp(),
    });

    // Send notification to landlord
    await FirebaseFirestore.instance
        .collection('notifications')
        .add({
      'userId': docId,
      'title': 'Account Verified!',
      'body':
          'Congratulations! Your landlord account has been verified.',
      'type': 'verification_approved',
      'isRead': false,
      'createdAt': FieldValue.serverTimestamp(),
    });

    onAction();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Landlord verified successfully!'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  // ✅ Reject landlord
  Future<void> _reject(
      BuildContext context, String reason) async {
    await FirebaseFirestore.instance
        .collection('users')
        .doc(docId)
        .update({
      'verificationStatus': 'rejected',
      'isVerified': false,
      'rejectionReason': reason,
      'rejectedAt': FieldValue.serverTimestamp(),
    });

    // Send notification
    await FirebaseFirestore.instance
        .collection('notifications')
        .add({
      'userId': docId,
      'title': 'Verification Rejected',
      'body':
          'Your verification was rejected. Reason: $reason',
      'type': 'verification_rejected',
      'isRead': false,
      'createdAt': FieldValue.serverTimestamp(),
    });

    onAction();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Landlord verification rejected.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _showRejectDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => _RejectReasonDialog(
        onReject: (reason) => _reject(context, reason),
      ),
    );
  }

  void _showRequestDocsDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => _RequestDocsDialog(
        userId: docId,
        userName: data['name'] ?? 'Landlord',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final name = data['name'] ?? 'Landlord';
    final email = data['email'] ?? 'N/A';
    final phone = data['phone'] ?? 'N/A';
    final cnic = data['cnic'] ?? 'N/A';
    final address = data['address'] ?? 'N/A';
    final image = data['profileImage'] ?? '';
    final cnicFront = data['cnicFrontImage'] ?? '';
    final cnicBack = data['cnicBackImage'] ?? '';
    final createdAt = data['createdAt'];
    String joinDateStr = '';
    if (createdAt is Timestamp) {
      final dt = createdAt.toDate();
      joinDateStr = '${dt.day}/${dt.month}/${dt.year}';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: Colors.orange.shade200, width: 1.5),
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
          // ── Header ──
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.orange.shade50,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
              ),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor:
                      Colors.orange.shade100,
                  backgroundImage: image.isNotEmpty
                      ? NetworkImage(image)
                      : null,
                  child: image.isEmpty
                      ? const Icon(Icons.person,
                          color: Colors.orange, size: 28)
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      Text(name,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16)),
                      Text(email,
                          style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 12)),
                      if (joinDateStr.isNotEmpty)
                        Text('Joined $joinDateStr',
                            style: const TextStyle(
                                color: Colors.grey,
                                fontSize: 11)),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.orange,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text('Pending',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),

          // ── Details ──
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _SectionLabel(
                    label: 'Personal Information'),
                const SizedBox(height: 10),
                _InfoRow(
                    icon: Icons.phone_outlined,
                    label: 'Phone',
                    value: phone),
                _InfoRow(
                    icon: Icons.credit_card_outlined,
                    label: 'CNIC',
                    value: cnic),
                _InfoRow(
                    icon: Icons.home_outlined,
                    label: 'Address',
                    value: address),

                const SizedBox(height: 14),

                // CNIC Images
                const _SectionLabel(label: 'CNIC Documents'),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _DocumentImage(
                        label: 'CNIC Front',
                        imageUrl: cnicFront,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _DocumentImage(
                        label: 'CNIC Back',
                        imageUrl: cnicBack,
                      ),
                    ),
                  ],
                ),

                // Number of properties
                const SizedBox(height: 14),
                FutureBuilder<QuerySnapshot>(
                  future: FirebaseFirestore.instance
                      .collection('properties')
                      .where('landlordId', isEqualTo: docId)
                      .get(),
                  builder: (context, snap) {
                    final count =
                        snap.data?.docs.length ?? 0;
                    return Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.deepPurple.shade50,
                        borderRadius:
                            BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.home_work_outlined,
                              color: Colors.deepPurple,
                              size: 16),
                          const SizedBox(width: 8),
                          Text(
                            '$count ${count == 1 ? 'property' : 'properties'} listed',
                            style: const TextStyle(
                                color: Colors.deepPurple,
                                fontSize: 13,
                                fontWeight:
                                    FontWeight.w600),
                          ),
                        ],
                      ),
                    );
                  },
                ),

                const SizedBox(height: 16),

                // ── Action Buttons ──
                Row(
                  children: [
                    // Approve
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () =>
                            _approve(context),
                        icon: const Icon(
                            Icons.check_circle_outline,
                            color: Colors.white,
                            size: 16),
                        label: const Text('Approve',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 13)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          padding:
                              const EdgeInsets.symmetric(
                                  vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Reject
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () =>
                            _showRejectDialog(context),
                        icon: const Icon(
                            Icons.cancel_outlined,
                            color: Colors.white,
                            size: 16),
                        label: const Text('Reject',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 13)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                          padding:
                              const EdgeInsets.symmetric(
                                  vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Request more docs
                    ElevatedButton(
                      onPressed: () =>
                          _showRequestDocsDialog(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor:
                            Colors.deepPurple.shade50,
                        padding: const EdgeInsets.symmetric(
                            vertical: 10, horizontal: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(10),
                        ),
                        elevation: 0,
                      ),
                      child: const Icon(
                          Icons.file_present_outlined,
                          color: Colors.deepPurple,
                          size: 20),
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
//  TAB 2 — PROPERTY VERIFICATION LIST
// ══════════════════════════════════════════
class _PropertyVerificationList extends StatelessWidget {
  final VoidCallback onAction;
  const _PropertyVerificationList({required this.onAction});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('properties')
          .where('verificationStatus', isEqualTo: 'pending')
          .orderBy('createdAt', descending: false)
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
          return _buildEmpty(
            icon: Icons.home_work_outlined,
            message: 'No pending property verifications.',
            subtitle: 'All properties have been reviewed.',
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: snapshot.data!.docs.length,
          itemBuilder: (context, index) {
            // ✅ Null-safe
            final data = snapshot.data!.docs[index].data()
                    as Map<String, dynamic>? ??
                {};
            final docId = snapshot.data!.docs[index].id;
            return _PropertyVerificationCard(
              data: data,
              docId: docId,
              onAction: onAction,
            );
          },
        );
      },
    );
  }
}

// ══════════════════════════════════════════
//  PROPERTY VERIFICATION CARD
// ══════════════════════════════════════════
class _PropertyVerificationCard extends StatelessWidget {
  final Map<String, dynamic> data;
  final String docId;
  final VoidCallback onAction;

  const _PropertyVerificationCard({
    required this.data,
    required this.docId,
    required this.onAction,
  });

  // ✅ Approve property
  Future<void> _approveProperty(BuildContext context) async {
    final landlordId = data['landlordId'] ?? '';
    await FirebaseFirestore.instance
        .collection('properties')
        .doc(docId)
        .update({
      'verificationStatus': 'verified',
      'isVerified': true,
      'isAvailable': true,
      'verifiedAt': FieldValue.serverTimestamp(),
    });

    if (landlordId.isNotEmpty) {
      await FirebaseFirestore.instance
          .collection('notifications')
          .add({
        'userId': landlordId,
        'title': 'Property Verified!',
        'body':
            '"${data['title'] ?? 'Your property'}" has been verified and is now live.',
        'type': 'property_verified',
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }

    onAction();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Property verified and listed!'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  // ✅ Reject property
  Future<void> _rejectProperty(
      BuildContext context, String reason) async {
    final landlordId = data['landlordId'] ?? '';
    await FirebaseFirestore.instance
        .collection('properties')
        .doc(docId)
        .update({
      'verificationStatus': 'rejected',
      'isVerified': false,
      'isAvailable': false,
      'rejectionReason': reason,
      'rejectedAt': FieldValue.serverTimestamp(),
    });

    if (landlordId.isNotEmpty) {
      await FirebaseFirestore.instance
          .collection('notifications')
          .add({
        'userId': landlordId,
        'title': 'Property Rejected',
        'body':
            '"${data['title'] ?? 'Your property'}" was rejected. Reason: $reason',
        'type': 'property_rejected',
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }

    onAction();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Property verification rejected.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _showRejectDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => _RejectReasonDialog(
        onReject: (reason) => _rejectProperty(context, reason),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final images = List<String>.from(data['images'] ?? []);
    final imageUrl = images.isNotEmpty ? images[0] : '';
    final title = data['title'] ?? 'Property';
    final type = data['type'] ?? '';
    final city = data['city'] ?? '';
    final area = data['area'] ?? '';
    final price = data['price'] ?? '0';
    final bedrooms = data['bedrooms'] ?? 0;
    final bathrooms = data['bathrooms'] ?? 0;
    final description = data['description'] ?? '';
    final landlordId = data['landlordId'] ?? '';

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: Colors.amber.shade300, width: 1.5),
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
          // ── Property image ──
          Stack(
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16),
                  topRight: Radius.circular(16),
                ),
                child: imageUrl.isNotEmpty
                    ? Image.network(imageUrl,
                        height: 180,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) =>
                            _imagePlaceholder())
                    : _imagePlaceholder(),
              ),
              Positioned(
                top: 10,
                left: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.amber.shade700,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text('Pending Review',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold)),
                ),
              ),
              Positioned(
                top: 10,
                right: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.deepPurple,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(type,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11)),
                ),
              ),
            ],
          ),

          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Title + price
                Row(
                  mainAxisAlignment:
                      MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(title,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16)),
                    ),
                    Text('Rs. $price/mo',
                        style: const TextStyle(
                            color: Colors.deepPurple,
                            fontWeight: FontWeight.bold,
                            fontSize: 14)),
                  ],
                ),
                const SizedBox(height: 4),

                // Location
                Row(
                  children: [
                    const Icon(Icons.location_on_outlined,
                        size: 13, color: Colors.grey),
                    const SizedBox(width: 3),
                    Text('$area, $city',
                        style: const TextStyle(
                            fontSize: 12, color: Colors.grey)),
                  ],
                ),
                const SizedBox(height: 8),

                // Features
                Row(
                  children: [
                    _MiniChip(
                        icon: Icons.bed_outlined,
                        label: '$bedrooms Beds'),
                    const SizedBox(width: 10),
                    _MiniChip(
                        icon: Icons.bathtub_outlined,
                        label: '$bathrooms Baths'),
                  ],
                ),
                const SizedBox(height: 10),

                // Description
                if (description.isNotEmpty) ...[
                  const _SectionLabel(
                      label: 'Description'),
                  const SizedBox(height: 6),
                  Text(
                    description.length > 200
                        ? '${description.substring(0, 200)}...'
                        : description,
                    style: const TextStyle(
                        fontSize: 12,
                        color: Colors.black87,
                        height: 1.5),
                  ),
                  const SizedBox(height: 10),
                ],

                // Landlord info
                FutureBuilder<DocumentSnapshot>(
                  future: FirebaseFirestore.instance
                      .collection('users')
                      .doc(landlordId)
                      .get(),
                  builder: (context, snap) {
                    // ✅ Null-safe
                    final lData = snap.data?.data()
                        as Map<String, dynamic>?;
                    final lName = lData?['name'] ?? 'Landlord';
                    final lImage =
                        lData?['profileImage'] ?? '';
                    final isLandlordVerified =
                        lData?['isVerified'] as bool? ??
                            false;

                    return Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius:
                            BorderRadius.circular(10),
                        border: Border.all(
                            color: Colors.grey.shade200),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 16,
                            backgroundImage: lImage.isNotEmpty
                                ? NetworkImage(lImage)
                                : null,
                            backgroundColor:
                                Colors.deepPurple.shade100,
                            child: lImage.isEmpty
                                ? const Icon(Icons.person,
                                    size: 16,
                                    color: Colors.deepPurple)
                                : null,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,
                              children: [
                                Text(lName,
                                    style: const TextStyle(
                                        fontWeight:
                                            FontWeight.w600,
                                        fontSize: 13)),
                                Text('Landlord',
                                    style: const TextStyle(
                                        color: Colors.grey,
                                        fontSize: 11)),
                              ],
                            ),
                          ),
                          // Landlord verification badge
                          Container(
                            padding:
                                const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: isLandlordVerified
                                  ? Colors.green.shade50
                                  : Colors.orange.shade50,
                              borderRadius:
                                  BorderRadius.circular(10),
                              border: Border.all(
                                  color: isLandlordVerified
                                      ? Colors.green
                                      : Colors.orange),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  isLandlordVerified
                                      ? Icons.verified
                                      : Icons.pending_outlined,
                                  size: 12,
                                  color: isLandlordVerified
                                      ? Colors.green
                                      : Colors.orange,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  isLandlordVerified
                                      ? 'Verified'
                                      : 'Unverified',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: isLandlordVerified
                                        ? Colors.green
                                        : Colors.orange,
                                    fontWeight:
                                        FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),

                const SizedBox(height: 14),

                // ── Action Buttons ──
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () =>
                            _approveProperty(context),
                        icon: const Icon(
                            Icons.check_circle_outline,
                            color: Colors.white,
                            size: 16),
                        label: const Text('Approve & List',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 12)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          padding:
                              const EdgeInsets.symmetric(
                                  vertical: 10),
                          shape: RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () =>
                            _showRejectDialog(context),
                        icon: const Icon(
                            Icons.cancel_outlined,
                            color: Colors.white,
                            size: 16),
                        label: const Text('Reject',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 12)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                          padding:
                              const EdgeInsets.symmetric(
                                  vertical: 10),
                          shape: RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius.circular(10)),
                        ),
                      ),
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

  Widget _imagePlaceholder() {
    return Container(
      height: 180,
      width: double.infinity,
      color: Colors.deepPurple.shade50,
      child:
          const Icon(Icons.home, size: 60, color: Colors.deepPurple),
    );
  }
}

// ══════════════════════════════════════════
//  TAB 3 — VERIFIED SUMMARY
// ══════════════════════════════════════════
class _VerifiedTab extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Verified landlords
          const _SectionLabel(label: 'Verified Landlords'),
          const SizedBox(height: 10),
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('users')
                .where('role', isEqualTo: 'landlord')
                .where('verificationStatus',
                    isEqualTo: 'verified')
                .orderBy('verifiedAt', descending: true)
                .limit(10)
                .snapshots(),
            builder: (context, snapshot) {
              if (!snapshot.hasData ||
                  snapshot.data!.docs.isEmpty) {
                return _buildEmpty(
                  icon: Icons.verified_user_outlined,
                  message: 'No verified landlords yet.',
                  subtitle: '',
                );
              }
              return Column(
                children: snapshot.data!.docs.map((doc) {
                  // ✅ Null-safe
                  final data = doc.data()
                          as Map<String, dynamic>? ??
                      {};
                  return _VerifiedUserRow(
                      data: data, docId: doc.id);
                }).toList(),
              );
            },
          ),

          const SizedBox(height: 20),

          // Recently rejected
          const _SectionLabel(
              label: 'Recently Rejected'),
          const SizedBox(height: 10),
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('users')
                .where('role', isEqualTo: 'landlord')
                .where('verificationStatus',
                    isEqualTo: 'rejected')
                .orderBy('rejectedAt', descending: true)
                .limit(5)
                .snapshots(),
            builder: (context, snapshot) {
              if (!snapshot.hasData ||
                  snapshot.data!.docs.isEmpty) {
                return const Text('No rejected accounts.',
                    style:
                        TextStyle(color: Colors.grey, fontSize: 13));
              }
              return Column(
                children: snapshot.data!.docs.map((doc) {
                  // ✅ Null-safe
                  final data = doc.data()
                          as Map<String, dynamic>? ??
                      {};
                  return _RejectedUserRow(data: data);
                }).toList(),
              );
            },
          ),

          const SizedBox(height: 30),
        ],
      ),
    );
  }
}

class _VerifiedUserRow extends StatelessWidget {
  final Map<String, dynamic> data;
  final String docId;
  const _VerifiedUserRow(
      {required this.data, required this.docId});

  @override
  Widget build(BuildContext context) {
    final name = data['name'] ?? 'Landlord';
    final email = data['email'] ?? '';
    final image = data['profileImage'] ?? '';
    final verifiedAt = data['verifiedAt'];
    String dateStr = '';
    if (verifiedAt is Timestamp) {
      final dt = verifiedAt.toDate();
      dateStr = '${dt.day}/${dt.month}/${dt.year}';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.green.shade100),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: Colors.green.shade50,
            backgroundImage: image.isNotEmpty
                ? NetworkImage(image)
                : null,
            child: image.isEmpty
                ? const Icon(Icons.person,
                    color: Colors.green, size: 20)
                : null,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13)),
                Text(email,
                    style: const TextStyle(
                        color: Colors.grey, fontSize: 11)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.verified,
                      color: Colors.green, size: 14),
                  SizedBox(width: 4),
                  Text('Verified',
                      style: TextStyle(
                          color: Colors.green,
                          fontSize: 11,
                          fontWeight: FontWeight.bold)),
                ],
              ),
              Text(dateStr,
                  style: const TextStyle(
                      fontSize: 10, color: Colors.grey)),
            ],
          ),
        ],
      ),
    );
  }
}

class _RejectedUserRow extends StatelessWidget {
  final Map<String, dynamic> data;
  const _RejectedUserRow({required this.data});

  @override
  Widget build(BuildContext context) {
    final name = data['name'] ?? 'Landlord';
    final reason =
        data['rejectionReason'] ?? 'No reason given';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red.shade100),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.red.shade50,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.cancel,
                color: Colors.red, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13)),
                Text('Reason: $reason',
                    style: const TextStyle(
                        color: Colors.grey,
                        fontSize: 11,
                        height: 1.4),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          const Text('Rejected',
              style: TextStyle(
                  color: Colors.red,
                  fontSize: 11,
                  fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════
//  REJECT REASON DIALOG
// ══════════════════════════════════════════
class _RejectReasonDialog extends StatefulWidget {
  final void Function(String reason) onReject;
  const _RejectReasonDialog({required this.onReject});

  @override
  State<_RejectReasonDialog> createState() =>
      _RejectReasonDialogState();
}

class _RejectReasonDialogState
    extends State<_RejectReasonDialog> {
  final _reasonController = TextEditingController();
  String _selectedPreset = '';

  final List<String> _presetReasons = [
    'Incomplete CNIC documents',
    'CNIC image unclear or unreadable',
    'Information does not match CNIC',
    'Suspicious or fraudulent activity',
    'Property images do not match description',
    'Incomplete property information',
    'Property already listed elsewhere',
    'Other',
  ];

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16)),
      title: const Row(
        children: [
          Icon(Icons.cancel_outlined, color: Colors.red),
          SizedBox(width: 8),
          Text('Rejection Reason',
              style: TextStyle(
                  color: Colors.red,
                  fontWeight: FontWeight.bold)),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Select a reason:',
                style: TextStyle(
                    fontSize: 13, color: Colors.grey)),
            const SizedBox(height: 8),
            // Preset reasons
            ...(_presetReasons.map((r) => GestureDetector(
                  onTap: () {
                    setState(() {
                      _selectedPreset = r;
                      if (r != 'Other') {
                        _reasonController.text = r;
                      }
                    });
                  },
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: _selectedPreset == r
                          ? Colors.red.shade50
                          : Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: _selectedPreset == r
                            ? Colors.red
                            : Colors.grey.shade300,
                      ),
                    ),
                    child: Text(r,
                        style: TextStyle(
                          fontSize: 13,
                          color: _selectedPreset == r
                              ? Colors.red
                              : Colors.black87,
                          fontWeight: _selectedPreset == r
                              ? FontWeight.w600
                              : FontWeight.normal,
                        )),
                  ),
                ))),

            if (_selectedPreset == 'Other') ...[
              const SizedBox(height: 8),
              TextField(
                controller: _reasonController,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: 'Type custom reason...',
                  hintStyle: const TextStyle(
                      color: Colors.grey, fontSize: 13),
                  border: OutlineInputBorder(
                      borderRadius:
                          BorderRadius.circular(10)),
                  focusedBorder: OutlineInputBorder(
                    borderRadius:
                        BorderRadius.circular(10),
                    borderSide: const BorderSide(
                        color: Colors.deepPurple),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () {
            final reason = _reasonController.text.trim();
            if (reason.isEmpty && _selectedPreset.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                    content: Text(
                        'Please select or enter a reason.')),
              );
              return;
            }
            Navigator.pop(context);
            widget.onReject(
                reason.isNotEmpty ? reason : _selectedPreset);
          },
          style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8))),
          child: const Text('Reject',
              style: TextStyle(color: Colors.white)),
        ),
      ],
    );
  }
}

// ══════════════════════════════════════════
//  REQUEST MORE DOCS DIALOG
// ══════════════════════════════════════════
class _RequestDocsDialog extends StatefulWidget {
  final String userId;
  final String userName;
  const _RequestDocsDialog(
      {required this.userId, required this.userName});

  @override
  State<_RequestDocsDialog> createState() =>
      _RequestDocsDialogState();
}

class _RequestDocsDialogState
    extends State<_RequestDocsDialog> {
  final _messageController = TextEditingController();
  bool _isSending = false;

  final List<String> _docOptions = [
    'Clear CNIC front image',
    'Clear CNIC back image',
    'Proof of property ownership',
    'Utility bill for address verification',
    'Recent photograph',
    'Bank statement',
  ];

  final Set<String> _selectedDocs = {};

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _sendRequest() async {
    final docs = _selectedDocs.toList().join(', ');
    final message = _messageController.text.trim();
    final fullMessage = docs.isNotEmpty
        ? 'Required documents: $docs. ${message.isNotEmpty ? message : ''}'
        : message;

    if (fullMessage.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content:
                Text('Please select documents or type a message.')),
      );
      return;
    }

    setState(() => _isSending = true);

    await FirebaseFirestore.instance
        .collection('notifications')
        .add({
      'userId': widget.userId,
      'title': 'Additional Documents Required',
      'body': fullMessage,
      'type': 'docs_requested',
      'isRead': false,
      'createdAt': FieldValue.serverTimestamp(),
    });

    await FirebaseFirestore.instance
        .collection('users')
        .doc(widget.userId)
        .update({
      'verificationStatus': 'docs_requested',
      'docsRequestedAt': FieldValue.serverTimestamp(),
    });

    setState(() => _isSending = false);
    if (mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Document request sent to landlord.'),
          backgroundColor: Colors.deepPurple,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16)),
      title: Row(
        children: [
          const Icon(Icons.file_present_outlined,
              color: Colors.deepPurple),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Request Documents\nfrom ${widget.userName}',
              style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Select required documents:',
                style:
                    TextStyle(fontSize: 13, color: Colors.grey)),
            const SizedBox(height: 8),
            ...(_docOptions.map((doc) => CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(doc,
                      style: const TextStyle(fontSize: 13)),
                  value: _selectedDocs.contains(doc),
                  activeColor: Colors.deepPurple,
                  onChanged: (val) {
                    setState(() {
                      if (val == true) {
                        _selectedDocs.add(doc);
                      } else {
                        _selectedDocs.remove(doc);
                      }
                    });
                  },
                ))),
            const SizedBox(height: 8),
            TextField(
              controller: _messageController,
              maxLines: 2,
              decoration: InputDecoration(
                hintText:
                    'Add a custom message (optional)...',
                hintStyle: const TextStyle(
                    color: Colors.grey, fontSize: 12),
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
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _isSending ? null : _sendRequest,
          style: ElevatedButton.styleFrom(
              backgroundColor: Colors.deepPurple,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8))),
          child: _isSending
              ? const SizedBox(
                  width: 16, height: 16,
                  child: CircularProgressIndicator(
                      color: Colors.white, strokeWidth: 2))
              : const Text('Send Request',
                  style: TextStyle(color: Colors.white)),
        ),
      ],
    );
  }
}

// ══════════════════════════════════════════
//  REUSABLE WIDGETS
// ══════════════════════════════════════════
class _TabBadge extends StatelessWidget {
  final int count;
  const _TabBadge({required this.count});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding:
          const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.red,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text('$count',
          style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.bold)),
    );
  }
}

class _StatBox extends StatelessWidget {
  final String label, value;
  final Color color;
  const _StatBox(
      {required this.label,
      required this.value,
      required this.color});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(
            vertical: 8, horizontal: 6),
        decoration: BoxDecoration(
          color: color.withOpacity(0.2),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Text(value,
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold)),
            Text(label,
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: Colors.white.withOpacity(0.8),
                    fontSize: 10)),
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
                borderRadius: BorderRadius.circular(2))),
        const SizedBox(width: 8),
        Text(label,
            style: const TextStyle(
                fontSize: 14, fontWeight: FontWeight.bold)),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label, value;
  const _InfoRow(
      {required this.icon,
      required this.label,
      required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, color: Colors.deepPurple, size: 16),
          const SizedBox(width: 8),
          Text('$label: ',
              style: const TextStyle(
                  color: Colors.grey, fontSize: 12)),
          Expanded(
            child: Text(value,
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600),
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    );
  }
}

class _DocumentImage extends StatelessWidget {
  final String label, imageUrl;
  const _DocumentImage(
      {required this.label, required this.imageUrl});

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
          onTap: imageUrl.isNotEmpty
              ? () => _viewFullImage(context)
              : null,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: imageUrl.isNotEmpty
                ? Image.network(
                    imageUrl,
                    height: 90,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        _placeholder(),
                  )
                : _placeholder(),
          ),
        ),
      ],
    );
  }

  void _viewFullImage(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            iconTheme:
                const IconThemeData(color: Colors.white),
            title: Text(label,
                style: const TextStyle(
                    color: Colors.white)),
          ),
          body: Center(
            child: InteractiveViewer(
              child: Image.network(imageUrl,
                  fit: BoxFit.contain),
            ),
          ),
        ),
      ),
    );
  }

  Widget _placeholder() {
    return Container(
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
          const SizedBox(height: 4),
          Text('Not uploaded',
              style: TextStyle(
                  color: Colors.grey.shade400,
                  fontSize: 10)),
        ],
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
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: Colors.grey),
        const SizedBox(width: 4),
        Text(label,
            style:
                const TextStyle(fontSize: 12, color: Colors.grey)),
      ],
    );
  }
}

Widget _buildEmpty({
  required IconData icon,
  required String message,
  required String subtitle,
}) {
  return Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 70, color: Colors.grey.shade300),
          const SizedBox(height: 16),
          Text(message,
              style: const TextStyle(
                  color: Colors.grey,
                  fontSize: 15,
                  fontWeight: FontWeight.w500),
              textAlign: TextAlign.center),
          if (subtitle.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(subtitle,
                style: const TextStyle(
                    color: Colors.grey, fontSize: 12),
                textAlign: TextAlign.center),
          ],
        ],
      ),
    ),
  );
}