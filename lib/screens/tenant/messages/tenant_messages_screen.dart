// =============================================================================
//  tenant_messages_screen.dart
//  WhatsApp-style conversations list for Tenant
//  Shows all landlords tenant has chatted with
//  Tapping any conversation opens TenantChatScreen
// =============================================================================
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'tenant_chat_screen.dart';

// =============================================================================
//  CONSTANTS
// =============================================================================
const Color _kPurple     = Color(0xFF6C4EF6);
const Color _kPurpleDeep = Color(0xFF4B2ECC);
const Color _kBg         = Color(0xFFF5F4FA);
const Color _kBorder     = Color(0xFFE8E6F0);
const Color _kGrey       = Color(0xFF9E9E9E);
const Color _kDark       = Color(0xFF1A1A2E);

// =============================================================================
//  TENANT MESSAGES SCREEN
// =============================================================================
class TenantMessagesScreen extends StatefulWidget {
  const TenantMessagesScreen({Key? key}) : super(key: key);

  @override
  State<TenantMessagesScreen> createState() =>
      _TenantMessagesScreenState();
}

class _TenantMessagesScreenState extends State<TenantMessagesScreen>
    with WidgetsBindingObserver {
  final String _tenantId = FirebaseAuth.instance.currentUser!.uid;
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _setOnline(true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _setOnline(false);
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _setOnline(true);
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) _setOnline(false);
  }

  void _setOnline(bool v) {
    FirebaseFirestore.instance
        .collection('presence')
        .doc(_tenantId)
        .set(
          {'isOnline': v, 'lastSeen': FieldValue.serverTimestamp()},
          SetOptions(merge: true),
        );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBg,
      appBar: _buildAppBar(),
      body: Column(
        children: [
          _buildSearchBar(),
          Expanded(child: _buildConversationList()),
        ],
      ),
    );
  }

  // ── AppBar ─────────────────────────────────────────────────────────────────
  AppBar _buildAppBar() {
    return AppBar(
      backgroundColor: _kPurple,
      foregroundColor: Colors.white,
      elevation: 0,
      title: const Text(
        'Messages',
        style: TextStyle(
            fontWeight: FontWeight.bold, fontSize: 20, color: Colors.white),
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.more_vert_rounded, color: Colors.white),
          onPressed: () {},
        ),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(0),
        child: Container(height: 1, color: Colors.white.withOpacity(0.15)),
      ),
    );
  }

  // ── Search Bar ─────────────────────────────────────────────────────────────
  Widget _buildSearchBar() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Container(
        decoration: BoxDecoration(
          color: _kBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _kBorder),
        ),
        child: TextField(
          controller: _searchCtrl,
          onChanged: (v) => setState(() => _searchQuery = v.toLowerCase()),
          style: const TextStyle(fontSize: 14, color: _kDark),
          decoration: InputDecoration(
            hintText: 'Search conversations...',
            hintStyle: TextStyle(color: _kGrey, fontSize: 14),
            prefixIcon:
                Icon(Icons.search_rounded, color: _kPurple, size: 22),
            suffixIcon: _searchQuery.isNotEmpty
                ? IconButton(
                    icon:
                        Icon(Icons.clear_rounded, color: _kGrey, size: 18),
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() => _searchQuery = '');
                    },
                  )
                : null,
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 13),
          ),
        ),
      ),
    );
  }

  // ── Conversations List ─────────────────────────────────────────────────────
  Widget _buildConversationList() {
    return StreamBuilder<QuerySnapshot>(
      // ✅ No orderBy — avoids Firestore composite index error
      // Sorting is done in Dart below
      stream: FirebaseFirestore.instance
          .collection('conversations')
          .where('tenantId', isEqualTo: _tenantId)
          .snapshots(),
      builder: (context, snapshot) {
        // Loading
        if (snapshot.connectionState == ConnectionState.waiting ||
            snapshot.connectionState == ConnectionState.none) {
          return const Center(
              child: CircularProgressIndicator(color: _kPurple));
        }

        // Error
        if (snapshot.hasError) {
          return _buildEmptyState(
            icon: Icons.error_outline_rounded,
            title: 'Something went wrong',
            sub: snapshot.error.toString(),
          );
        }

        // No conversations at all
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return _buildEmptyState(
            icon: Icons.chat_bubble_outline_rounded,
            title: 'No conversations yet',
            sub: 'Contact a landlord from any property listing',
          );
        }

        // ✅ Sort by lastMessageTime descending in Dart
        final allDocs = snapshot.data!.docs.toList();
        allDocs.sort((a, b) {
          final aData = a.data() as Map<String, dynamic>;
          final bData = b.data() as Map<String, dynamic>;
          final aTime = aData['lastMessageTime'];
          final bTime = bData['lastMessageTime'];
          if (aTime == null && bTime == null) return 0;
          if (aTime == null) return 1;
          if (bTime == null) return -1;
          final aDate = (aTime as Timestamp).toDate();
          final bDate = (bTime as Timestamp).toDate();
          return bDate.compareTo(aDate); // descending
        });

        // Filter by search
        final docs = allDocs.where((doc) {
          final d    = doc.data() as Map<String, dynamic>;
          final name = (d['landlordName']  ?? '').toString().toLowerCase();
          final msg  = (d['lastMessage']   ?? '').toString().toLowerCase();
          final prop = (d['propertyTitle'] ?? '').toString().toLowerCase();
          return name.contains(_searchQuery) ||
              msg.contains(_searchQuery) ||
              prop.contains(_searchQuery);
        }).toList();

        // No search results
        if (docs.isEmpty) {
          return _buildEmptyState(
            icon: Icons.search_off_rounded,
            title: 'No results for "$_searchQuery"',
            sub: 'Try a different name or message',
          );
        }

        return ListView.separated(
          padding: EdgeInsets.zero,
          itemCount: docs.length,
          separatorBuilder: (_, __) =>
              Divider(height: 1, indent: 84, color: _kBorder),
          itemBuilder: (context, i) {
            final doc  = docs[i];
            final data = doc.data() as Map<String, dynamic>;
            return _ConversationTile(
              doc: doc,
              data: data,
              tenantId: _tenantId,
            );
          },
        );
      },
    );
  }

  // ── Empty State ────────────────────────────────────────────────────────────
  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String sub,
  }) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: _kPurple.withOpacity(0.08),
              shape: BoxShape.circle,
            ),
            child:
                Icon(icon, size: 54, color: _kPurple.withOpacity(0.5)),
          ),
          const SizedBox(height: 18),
          Text(title,
              style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: _kDark)),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Text(sub,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: _kGrey)),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
//  CONVERSATION TILE — one row per landlord
// =============================================================================
class _ConversationTile extends StatelessWidget {
  final QueryDocumentSnapshot doc;
  final Map<String, dynamic>  data;
  final String                tenantId;

  const _ConversationTile({
    required this.doc,
    required this.data,
    required this.tenantId,
  });

  @override
  Widget build(BuildContext context) {
    final landlordId    = data['landlordId']    ?? '';
    final landlordName  = data['landlordName']  ?? 'Landlord';
    final landlordImage = data['landlordImage'] ?? '';
    final propertyTitle = data['propertyTitle'] ?? '';
    final propertyId    = data['propertyId']    ?? '';
    final lastMessage   = data['lastMessage']   ?? '';
    final unread        = (data['unreadByTenant'] ?? 0) as int;
    final isUnread      = unread > 0;

    DateTime lastTime = DateTime.now();
    if (data['lastMessageTime'] != null) {
      lastTime = (data['lastMessageTime'] as Timestamp).toDate();
    }

    return Material(
      color: isUnread ? _kPurple.withOpacity(0.04) : Colors.white,
      child: InkWell(
        onTap: () {
          // Mark as read
          FirebaseFirestore.instance
              .collection('conversations')
              .doc(doc.id)
              .update({'unreadByTenant': 0});

          // Open chat
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => TenantChatScreen(
                landlordId   : landlordId,
                propertyId   : propertyId,
                propertyTitle: propertyTitle,
              ),
            ),
          );
        },
        child: Padding(
          padding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              // ── Avatar with online dot ──
              _OnlineAvatar(
                userId  : landlordId,
                imageUrl: landlordImage,
                name    : landlordName,
              ),
              const SizedBox(width: 14),

              // ── Info ──
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Name + time
                    Row(
                      mainAxisAlignment:
                          MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            landlordName,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: isUnread
                                  ? FontWeight.bold
                                  : FontWeight.w600,
                              color: _kDark,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          _formatTime(lastTime),
                          style: TextStyle(
                            fontSize: 11,
                            color: isUnread ? _kPurple : _kGrey,
                            fontWeight: isUnread
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                        ),
                      ],
                    ),

                    // Property tag
                    if (propertyTitle.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Icon(Icons.home_outlined,
                              size: 11,
                              color: _kPurple.withOpacity(0.7)),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(
                              propertyTitle,
                              style: TextStyle(
                                  fontSize: 11,
                                  color: _kPurple.withOpacity(0.8)),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],

                    const SizedBox(height: 4),

                    // Last message + unread badge
                    Row(
                      children: [
                        Expanded(
                          child: _TypingOrMessage(
                            conversationId: doc.id,
                            otherUserId   : landlordId,
                            lastMessage   : lastMessage,
                            isUnread      : isUnread,
                          ),
                        ),
                        if (isUnread)
                          Container(
                            margin:
                                const EdgeInsets.only(left: 8),
                            padding: const EdgeInsets.all(5),
                            decoration: const BoxDecoration(
                              color: _kPurple,
                              shape: BoxShape.circle,
                            ),
                            constraints: const BoxConstraints(
                                minWidth: 20, minHeight: 20),
                            child: Text(
                              '$unread',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  fontSize: 10,
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatTime(DateTime t) {
    final now  = DateTime.now();
    final diff = now.difference(t);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    if (diff.inDays < 7) return '${diff.inDays}d';
    return '${t.day}/${t.month}/${t.year}';
  }
}

// =============================================================================
//  TYPING OR LAST MESSAGE — inside tile
// =============================================================================
class _TypingOrMessage extends StatelessWidget {
  final String conversationId;
  final String otherUserId;
  final String lastMessage;
  final bool   isUnread;

  const _TypingOrMessage({
    required this.conversationId,
    required this.otherUserId,
    required this.lastMessage,
    required this.isUnread,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('conversations')
          .doc(conversationId)
          .snapshots(),
      builder: (context, snap) {
        final d = snap.data?.data() as Map<String, dynamic>?;
        final typingUsers = d?['typingUsers'] as List? ?? [];
        final isTyping    = typingUsers.contains(otherUserId);

        if (isTyping) {
          return Text(
            'typing...',
            style: TextStyle(
              fontSize: 13,
              color: _kPurple,
              fontStyle: FontStyle.italic,
              fontWeight: FontWeight.w500,
            ),
          );
        }

        return Text(
          lastMessage.isEmpty ? 'Say hello!' : lastMessage,
          style: TextStyle(
            fontSize: 13,
            color: isUnread ? _kDark : _kGrey,
            fontWeight:
                isUnread ? FontWeight.w500 : FontWeight.normal,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        );
      },
    );
  }
}

// =============================================================================
//  ONLINE AVATAR (reusable)
// =============================================================================
class _OnlineAvatar extends StatelessWidget {
  final String userId;
  final String imageUrl;
  final String name;
  final double radius;

  const _OnlineAvatar({
    required this.userId,
    required this.imageUrl,
    required this.name,
    this.radius = 28,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream: userId.isNotEmpty
          ? FirebaseFirestore.instance
              .collection('presence')
              .doc(userId)
              .snapshots()
          : const Stream.empty(),
      builder: (context, snap) {
        final d        = snap.data?.data() as Map<String, dynamic>?;
        final isOnline = d?['isOnline'] == true;

        return Stack(
          children: [
            CircleAvatar(
              radius: radius,
              backgroundColor: _kPurple.withOpacity(0.15),
              backgroundImage: imageUrl.isNotEmpty
                  ? NetworkImage(imageUrl)
                  : null,
              child: imageUrl.isEmpty
                  ? Text(
                      name.isNotEmpty ? name[0].toUpperCase() : '?',
                      style: TextStyle(
                        color: _kPurple,
                        fontWeight: FontWeight.bold,
                        fontSize: radius * 0.65,
                      ),
                    )
                  : null,
            ),
            if (isOnline)
              Positioned(
                right: 1,
                bottom: 1,
                child: Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: Colors.green,
                    shape: BoxShape.circle,
                    border:
                        Border.all(color: Colors.white, width: 2),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}