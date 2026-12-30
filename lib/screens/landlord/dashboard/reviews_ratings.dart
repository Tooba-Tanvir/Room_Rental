import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class ReviewsRatingsScreen extends StatefulWidget {
  const ReviewsRatingsScreen({Key? key}) : super(key: key);

  @override
  State<ReviewsRatingsScreen> createState() =>
      _ReviewsRatingsScreenState();
}

class _ReviewsRatingsScreenState
    extends State<ReviewsRatingsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final String landlordId =
      FirebaseAuth.instance.currentUser!.uid;
  int _selectedStarFilter = 0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // ---- Submit Reply ----
  void _submitReply(String reviewId, String reply) async {
    await FirebaseFirestore.instance
        .collection('reviews')
        .doc(reviewId)
        .update({
      'landlordReply': reply,
      'repliedAt': FieldValue.serverTimestamp(),
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Reply posted successfully'),
        backgroundColor: Colors.green,
      ),
    );
  }

  // ---- Show Reply Dialog ----
  void _showReplyDialog(
      String reviewId, String? existingReply) {
    final TextEditingController replyController =
        TextEditingController(text: existingReply ?? '');

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: Text(
          existingReply != null
              ? 'Edit Reply'
              : 'Write a Reply',
        ),
        content: TextField(
          controller: replyController,
          maxLines: 4,
          decoration: InputDecoration(
            hintText: 'Write your reply here...',
            filled: true,
            fillColor: Colors.grey.shade100,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final reply = replyController.text.trim();
              if (reply.isNotEmpty) {
                Navigator.pop(context);
                _submitReply(reviewId, reply);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.deepPurple,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text('Post Reply'),
          ),
        ],
      ),
    );
  }

  // ---- Calculate Stats ----
  Future<Map<String, dynamic>> _calculateStats() async {
    final snapshot = await FirebaseFirestore.instance
        .collection('reviews')
        .where('landlordId', isEqualTo: landlordId)
        .get();

    if (snapshot.docs.isEmpty) {
      return {
        'average': 0.0,
        'total': 0,
        'stars': {5: 0, 4: 0, 3: 0, 2: 0, 1: 0},
      };
    }

    double totalRating = 0;
    Map<int, int> starCounts = {
      5: 0,
      4: 0,
      3: 0,
      2: 0,
      1: 0
    };

    for (var doc in snapshot.docs) {
      final rating =
          int.tryParse(doc['rating'].toString()) ?? 0;
      totalRating += rating;
      if (starCounts.containsKey(rating)) {
        starCounts[rating] = starCounts[rating]! + 1;
      }
    }

    return {
      'average': totalRating / snapshot.docs.length,
      'total': snapshot.docs.length,
      'stars': starCounts,
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: const Text(
          'Reviews & Ratings',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        elevation: 0,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          tabs: const [
            Tab(text: 'All Reviews'),
            Tab(text: 'Needs Reply'),
          ],
        ),
      ),
      body: Column(
        children: [

          // ---- Rating Summary ----
          FutureBuilder<Map<String, dynamic>>(
            future: _calculateStats(),
            builder: (context, snapshot) {
              final average =
                  snapshot.data?['average'] ?? 0.0;
              final total =
                  snapshot.data?['total'] ?? 0;
              final stars =
                  snapshot.data?['stars'] ??
                      {5: 0, 4: 0, 3: 0, 2: 0, 1: 0};

              return Container(
                color: Colors.deepPurple,
                padding: const EdgeInsets.fromLTRB(
                    16, 0, 16, 20),
                child: Row(
                  children: [

                    // Average Score
                    Column(
                      children: [
                        Text(
                          average.toStringAsFixed(1),
                          style: const TextStyle(
                            fontSize: 48,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        Row(
                          children: List.generate(5, (i) {
                            return Icon(
                              i < average.round()
                                  ? Icons.star
                                  : Icons.star_border,
                              color: Colors.amber,
                              size: 16,
                            );
                          }),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$total reviews',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(width: 24),

                    // Star Breakdown
                    Expanded(
                      child: Column(
                        children: [5, 4, 3, 2, 1]
                            .map((star) {
                          final count =
                              (stars as Map)[star] ?? 0;
                          final percent = total > 0
                              ? count / total
                              : 0.0;

                          return Padding(
                            padding:
                                const EdgeInsets.symmetric(
                                    vertical: 2),
                            child: Row(
                              children: [
                                Text(
                                  '$star',
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.star,
                                  color: Colors.amber,
                                  size: 12,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
  child: ClipRRect(
    borderRadius: BorderRadius.circular(4),
    child: LinearProgressIndicator(
      value: percent.toDouble(),
      backgroundColor: Colors.white24,
      color: Colors.amber,
      minHeight: 6,
    ),
  ),
),const SizedBox(width: 8),
                                Text(
                                  '$count',
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),

          // ---- Star Filter ----
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(
                vertical: 10, horizontal: 16),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [

                  // All filter
                  GestureDetector(
                    onTap: () => setState(
                        () => _selectedStarFilter = 0),
                    child: Container(
                      margin:
                          const EdgeInsets.only(right: 8),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: _selectedStarFilter == 0
                            ? Colors.deepPurple
                            : Colors.grey.shade100,
                        borderRadius:
                            BorderRadius.circular(20),
                        border: Border.all(
                          color: _selectedStarFilter == 0
                              ? Colors.deepPurple
                              : Colors.grey.shade300,
                        ),
                      ),
                      child: Text(
                        'All',
                        style: TextStyle(
                          color: _selectedStarFilter == 0
                              ? Colors.white
                              : Colors.grey.shade700,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),

                  // Star filters
                  ...[5, 4, 3, 2, 1].map((star) {
                    final isSelected =
                        _selectedStarFilter == star;
                    return GestureDetector(
                      onTap: () => setState(
                          () => _selectedStarFilter = star),
                      child: Container(
                        margin: const EdgeInsets.only(
                            right: 8),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? Colors.deepPurple
                              : Colors.grey.shade100,
                          borderRadius:
                              BorderRadius.circular(20),
                          border: Border.all(
                            color: isSelected
                                ? Colors.deepPurple
                                : Colors.grey.shade300,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.star,
                              size: 14,
                              color: isSelected
                                  ? Colors.white
                                  : Colors.amber,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '$star',
                              style: TextStyle(
                                color: isSelected
                                    ? Colors.white
                                    : Colors.grey.shade700,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ],
              ),
            ),
          ),

          // ---- Tab Views ----
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [

                // All Reviews
                _ReviewsList(
                  stream: _selectedStarFilter == 0
                      ? FirebaseFirestore.instance
                          .collection('reviews')
                          .where('landlordId',
                              isEqualTo: landlordId)
                          .orderBy('createdAt',
                              descending: true)
                          .snapshots()
                      : FirebaseFirestore.instance
                          .collection('reviews')
                          .where('landlordId',
                              isEqualTo: landlordId)
                          .where('rating',
                              isEqualTo:
                                  _selectedStarFilter)
                          .orderBy('createdAt',
                              descending: true)
                          .snapshots(),
                  onReply: _showReplyDialog,
                  emptyMessage: 'No reviews yet',
                ),

                // Needs Reply
                _ReviewsList(
                  stream: FirebaseFirestore.instance
                      .collection('reviews')
                      .where('landlordId',
                          isEqualTo: landlordId)
                      .where('landlordReply', isNull: true)
                      .orderBy('createdAt',
                          descending: true)
                      .snapshots(),
                  onReply: _showReplyDialog,
                  emptyMessage:
                      'All reviews have been replied to',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// =====================
// Reviews List
// =====================
class _ReviewsList extends StatelessWidget {
  final Stream<QuerySnapshot> stream;
  final Function(String, String?) onReply;
  final String emptyMessage;

  const _ReviewsList({
    required this.stream,
    required this.onReply,
    required this.emptyMessage,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: stream,
      builder: (context, snapshot) {

        // Loading
        if (snapshot.connectionState ==
            ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(
              color: Colors.deepPurple,
            ),
          );
        }

        // Error
        if (snapshot.hasError) {
          return const Center(
            child: Text('Something went wrong.'),
          );
        }

        // Empty
        if (!snapshot.hasData ||
            snapshot.data!.docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.star_outline,
                  size: 80,
                  color: Colors.grey.shade300,
                ),
                const SizedBox(height: 16),
                Text(
                  emptyMessage,
                  style: TextStyle(
                    fontSize: 18,
                    color: Colors.grey.shade500,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: snapshot.data!.docs.length,
          itemBuilder: (context, index) {
            final doc = snapshot.data!.docs[index];
            final data =
                doc.data() as Map<String, dynamic>;

            return _ReviewCard(
              reviewId: doc.id,
              data: data,
              onReply: onReply,
            );
          },
        );
      },
    );
  }
}

// =====================
// Review Card
// =====================
class _ReviewCard extends StatelessWidget {
  final String reviewId;
  final Map<String, dynamic> data;
  final Function(String, String?) onReply;

  const _ReviewCard({
    required this.reviewId,
    required this.data,
    required this.onReply,
  });

  @override
  Widget build(BuildContext context) {
    final tenantName = data['tenantName'] ?? 'Anonymous';
    final tenantImage = data['tenantImage'] ?? '';
    final propertyTitle = data['propertyTitle'] ?? '';
    final rating =
        int.tryParse(data['rating'].toString()) ?? 0;
    final review = data['review'] ?? '';
    final landlordReply = data['landlordReply'];
    final createdAt = data['createdAt'] != null
        ? (data['createdAt'] as Timestamp).toDate()
        : DateTime.now();

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [

          // ---- Header ----
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [

                // Avatar
                CircleAvatar(
                  radius: 24,
                  backgroundColor:
                      Colors.deepPurple.shade100,
                  backgroundImage: tenantImage.isNotEmpty
                      ? NetworkImage(tenantImage)
                      : null,
                  child: tenantImage.isEmpty
                      ? const Icon(
                          Icons.person,
                          color: Colors.deepPurple,
                          size: 24,
                        )
                      : null,
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [

                      // Name and Date
                      Row(
                        mainAxisAlignment:
                            MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            tenantName,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '${createdAt.day}/${createdAt.month}/${createdAt.year}',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade400,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 2),

                      // Property
                      if (propertyTitle.isNotEmpty)
                        Text(
                          propertyTitle,
                          style: TextStyle(
                            fontSize: 12,
                            color:
                                Colors.deepPurple.shade300,
                          ),
                        ),

                      const SizedBox(height: 6),

                      // Star Rating
                      Row(
                        children: List.generate(5, (i) {
                          return Icon(
                            i < rating
                                ? Icons.star
                                : Icons.star_border,
                            color: Colors.amber,
                            size: 18,
                          );
                        }),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // ---- Review Text ----
          if (review.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  14, 0, 14, 14),
              child: Text(
                review,
                style: const TextStyle(
                  fontSize: 14,
                  color: Colors.black87,
                  height: 1.5,
                ),
              ),
            ),

          // ---- Landlord Reply ----
          if (landlordReply != null) ...[
            Container(
              margin: const EdgeInsets.fromLTRB(
                  14, 0, 14, 0),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.deepPurple.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Colors.deepPurple.shade100,
                ),
              ),
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.reply,
                        size: 14,
                        color: Colors.deepPurple,
                      ),
                      const SizedBox(width: 4),
                      const Text(
                        'Your reply',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.deepPurple,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    landlordReply,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Colors.black87,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],

          // ---- Action Buttons ----
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [

                // Reply / Edit Reply Button
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () =>
                        onReply(reviewId, landlordReply),
                    icon: Icon(
                      landlordReply != null
                          ? Icons.edit_outlined
                          : Icons.reply,
                      size: 16,
                    ),
                    label: Text(
                      landlordReply != null
                          ? 'Edit Reply'
                          : 'Reply',
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.deepPurple,
                      side: const BorderSide(
                          color: Colors.deepPurple),
                      shape: RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),

                const SizedBox(width: 10),

                // Report Button
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      ScaffoldMessenger.of(context)
                          .showSnackBar(
                        const SnackBar(
                          content: Text(
                              'Review reported to admin'),
                          backgroundColor: Colors.red,
                        ),
                      );
                    },
                    icon: const Icon(
                      Icons.flag_outlined,
                      size: 16,
                    ),
                    label: const Text('Report'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                      side: const BorderSide(
                          color: Colors.red),
                      shape: RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}