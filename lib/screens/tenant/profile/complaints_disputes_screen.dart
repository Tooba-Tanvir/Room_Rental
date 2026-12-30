import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class TenantComplaintsDisputesScreen extends StatefulWidget {
  const TenantComplaintsDisputesScreen({Key? key}) : super(key: key);

  @override
  State<TenantComplaintsDisputesScreen> createState() =>
      _TenantComplaintsDisputesScreenState();
}

class _TenantComplaintsDisputesScreenState
    extends State<TenantComplaintsDisputesScreen>
    with SingleTickerProviderStateMixin {

  late TabController _tabController;
  final String tenantId = FirebaseAuth.instance.currentUser!.uid;

  String? filterPropertyId;
  bool isLoadingProperty = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // ================= STREAM (FIXED) =================
  Stream<QuerySnapshot> _getFilteredStream(String status) {
    Query query = FirebaseFirestore.instance
        .collection('complaints')
        .where('tenantId', isEqualTo: tenantId);

    if (filterPropertyId != null) {
      query = query.where('propertyId', isEqualTo: filterPropertyId);
    }

    // ✅ SAFE STATUS MATCH (case fix)
    query = query.where(
      'status',
      isEqualTo: _normalizeStatus(status),
    );

    return query.snapshots(); // ❌ removed orderBy crash risk
  }

  // ================= STATUS FIX =================
  String _normalizeStatus(String status) {
    switch (status.toLowerCase()) {
      case 'open':
        return 'Open';
      case 'under review':
        return 'Under Review';
      case 'resolved':
        return 'Resolved';
      default:
        return status;
    }
  }

  // ================= UI =================
  @override
  Widget build(BuildContext context) {
    if (isLoadingProperty) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Complaints & Disputes'),
          backgroundColor: Colors.deepPurple,
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Complaints & Disputes'),
        backgroundColor: Colors.deepPurple,
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Open'),
            Tab(text: 'Under Review'),
            Tab(text: 'Resolved'),
          ],
        ),
      ),

      body: TabBarView(
        controller: _tabController,
        children: [
          _ComplaintsList(stream: _getFilteredStream('Open')),
          _ComplaintsList(stream: _getFilteredStream('Under Review')),
          _ComplaintsList(stream: _getFilteredStream('Resolved')),
        ],
      ),
    );
  }
}

//
// ================= LIST WIDGET =================
//
class _ComplaintsList extends StatelessWidget {
  final Stream<QuerySnapshot> stream;

  const _ComplaintsList({required this.stream});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: stream,
      builder: (context, snapshot) {

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(child: Text("Error: ${snapshot.error}"));
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const Center(child: Text("No complaints found"));
        }

        final docs = snapshot.data!.docs;

        return ListView.builder(
          itemCount: docs.length,
          itemBuilder: (context, i) {
            final data = docs[i].data() as Map<String, dynamic>;

            return Card(
              margin: const EdgeInsets.all(10),
              child: ListTile(
                title: Text(data['title'] ?? ''),
                subtitle: Text(data['description'] ?? ''),
                trailing: Text(
                  data['status'] ?? '',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            );
          },
        );
      },
    );
  }
}