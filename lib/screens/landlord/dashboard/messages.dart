import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

// =====================================================================
// LANDLORD SIDE ONLY — Chat System
// FIXED: Removed orderBy from Firestore query → client-side sort
//        This eliminates the composite-index error that caused the
//        "Something went wrong" flash after 1 sec.
// =====================================================================

// =====================================================================
// 1. LANDLORD MESSAGES SCREEN
// =====================================================================
class LandlordMessagesScreen extends StatefulWidget {
  const LandlordMessagesScreen({Key? key}) : super(key: key);

  @override
  State<LandlordMessagesScreen> createState() => _LandlordMessagesScreenState();
}

class _LandlordMessagesScreenState extends State<LandlordMessagesScreen>
    with WidgetsBindingObserver {
  final String _landlordId = FirebaseAuth.instance.currentUser!.uid;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _setOnlineStatus(true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _setOnlineStatus(false);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _setOnlineStatus(true);
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _setOnlineStatus(false);
    }
  }

  void _setOnlineStatus(bool isOnline) {
    FirebaseFirestore.instance.collection('presence').doc(_landlordId).set({
      'isOnline': isOnline,
      'lastSeen': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: const Text(
          'Messages',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Column(
        children: [
          // ── Search Bar ──
          Container(
            color: Colors.white,
            padding: const EdgeInsets.all(12),
            child: TextField(
              onChanged: (v) => setState(() => _searchQuery = v.toLowerCase()),
              decoration: InputDecoration(
                hintText: 'Search conversations...',
                prefixIcon:
                    const Icon(Icons.search, color: Colors.deepPurple),
                filled: true,
                fillColor: Colors.grey.shade100,
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),

          // ── Conversations List ──
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('conversations')
                  // ✅ FIX: Only filter by landlordId — NO orderBy here.
                  //    orderBy('lastMessageTime') + where('landlordId')
                  //    requires a composite index; without it Firestore
                  //    returns cached data briefly then throws an error.
                  //    We sort client-side instead (see docs sort below).
                  .where('landlordId', isEqualTo: _landlordId)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                      child: CircularProgressIndicator(
                          color: Colors.deepPurple));
                }

                // ✅ FIX: Show the real error so you can debug if needed
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.cloud_off_rounded,
                              size: 56, color: Colors.red.shade300),
                          const SizedBox(height: 12),
                          const Text('Could not load messages.',
                              style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 15)),
                          const SizedBox(height: 8),
                          Text(
                            snapshot.error.toString(),
                            style: const TextStyle(
                                fontSize: 11, color: Colors.grey),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  );
                }

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return _EmptyState(
                    icon: Icons.chat_bubble_outline,
                    title: 'No conversations yet',
                    subtitle: 'Tenant messages will appear here',
                  );
                }

                // ✅ FIX: Client-side sort by lastMessageTime descending
                final docs = snapshot.data!.docs.toList()
                  ..sort((a, b) {
                    final aData = a.data() as Map<String, dynamic>;
                    final bData = b.data() as Map<String, dynamic>;
                    final aTime = aData['lastMessageTime'];
                    final bTime = bData['lastMessageTime'];
                    if (aTime == null && bTime == null) return 0;
                    if (aTime == null) return 1;
                    if (bTime == null) return -1;
                    return (bTime as Timestamp)
                        .compareTo(aTime as Timestamp);
                  });

                // Apply search filter after sort
                final filtered = _searchQuery.isEmpty
                    ? docs
                    : docs.where((doc) {
                        final data =
                            doc.data() as Map<String, dynamic>;
                        final name = (data['tenantName'] ?? '')
                            .toString()
                            .toLowerCase();
                        final msg = (data['lastMessage'] ?? '')
                            .toString()
                            .toLowerCase();
                        return name.contains(_searchQuery) ||
                            msg.contains(_searchQuery);
                      }).toList();

                if (filtered.isEmpty) {
                  return Center(
                    child: Text(
                      'No results for "$_searchQuery"',
                      style: TextStyle(
                          fontSize: 16, color: Colors.grey.shade500),
                    ),
                  );
                }

                return ListView.separated(
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) =>
                      Divider(height: 1, color: Colors.grey.shade200),
                  itemBuilder: (context, index) {
                    final doc = filtered[index];
                    final data = doc.data() as Map<String, dynamic>;
                    return _ConversationTile(
                      conversationId: doc.id,
                      data: data,
                      landlordId: _landlordId,
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// =====================================================================
// 2. CONVERSATION TILE
// =====================================================================
class _ConversationTile extends StatelessWidget {
  final String conversationId;
  final Map<String, dynamic> data;
  final String landlordId;

  const _ConversationTile({
    required this.conversationId,
    required this.data,
    required this.landlordId,
  });

  @override
  Widget build(BuildContext context) {
    final tenantName    = data['tenantName']    ?? 'Unknown';
    final tenantId      = data['tenantId']      ?? '';
    final tenantImage   = data['tenantImage']   ?? '';
    final propertyTitle = data['propertyTitle'] ?? '';
    final lastMessage   = data['lastMessage']   ?? '';
    final unreadCount   = data['unreadByLandlord'] ?? 0;
    final lastMessageTime = data['lastMessageTime'] != null
        ? (data['lastMessageTime'] as Timestamp).toDate()
        : DateTime.now();
    final isUnread = unreadCount > 0;

    return InkWell(
      onTap: () {
        // Mark as read
        FirebaseFirestore.instance
            .collection('conversations')
            .doc(conversationId)
            .update({'unreadByLandlord': 0});

        FirebaseFirestore.instance
            .collection('conversations')
            .doc(conversationId)
            .collection('messages')
            .where('senderId', isEqualTo: tenantId)
            .where('isRead', isEqualTo: false)
            .get()
            .then((snap) {
          final batch = FirebaseFirestore.instance.batch();
          for (final doc in snap.docs) {
            batch.update(doc.reference, {'isRead': true});
          }
          batch.commit();
        });

        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => LandlordChatScreen(
              conversationId: conversationId,
              tenantId: tenantId,
              tenantName: tenantName,
              tenantImage: tenantImage,
              propertyTitle: propertyTitle,
              landlordId: landlordId,
            ),
          ),
        );
      },
      child: Container(
        color: isUnread ? Colors.deepPurple.shade50 : Colors.white,
        padding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            _OnlineAvatar(
              userId: tenantId,
              imageUrl: tenantImage,
              name: tenantName,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        tenantName,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: isUnread
                              ? FontWeight.bold
                              : FontWeight.w500,
                        ),
                      ),
                      Text(
                        _formatTime(lastMessageTime),
                        style: TextStyle(
                          fontSize: 11,
                          color:
                              isUnread ? Colors.deepPurple : Colors.grey,
                          fontWeight: isUnread
                              ? FontWeight.bold
                              : FontWeight.normal,
                        ),
                      ),
                    ],
                  ),
                  if (propertyTitle.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      propertyTitle,
                      style: TextStyle(
                          fontSize: 11,
                          color: Colors.deepPurple.shade300),
                    ),
                  ],
                  const SizedBox(height: 3),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: _TypingOrLastMessage(
                          conversationId: conversationId,
                          tenantId: tenantId,
                          lastMessage: lastMessage,
                          isUnread: isUnread,
                        ),
                      ),
                      if (isUnread)
                        Container(
                          padding: const EdgeInsets.all(5),
                          decoration: const BoxDecoration(
                            color: Colors.deepPurple,
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '$unreadCount',
                            style: const TextStyle(
                              fontSize: 10,
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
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
      ),
    );
  }

  String _formatTime(DateTime time) {
    final now  = DateTime.now();
    final diff = now.difference(time);
    if (diff.inMinutes < 1)  return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24)   return '${diff.inHours}h ago';
    if (diff.inDays < 7)     return '${diff.inDays}d ago';
    return '${time.day}/${time.month}/${time.year}';
  }
}

// =====================================================================
// 3. LANDLORD CHAT SCREEN
// =====================================================================
class LandlordChatScreen extends StatefulWidget {
  final String conversationId;
  final String tenantId;
  final String tenantName;
  final String tenantImage;
  final String propertyTitle;
  final String landlordId;

  const LandlordChatScreen({
    Key? key,
    required this.conversationId,
    required this.tenantId,
    required this.tenantName,
    required this.tenantImage,
    required this.propertyTitle,
    required this.landlordId,
  }) : super(key: key);

  @override
  State<LandlordChatScreen> createState() => _LandlordChatScreenState();
}

class _LandlordChatScreenState extends State<LandlordChatScreen>
    with WidgetsBindingObserver {
  final TextEditingController _msgCtrl    = TextEditingController();
  final ScrollController      _scrollCtrl = ScrollController();
  final FocusNode             _focusNode  = FocusNode();

  String _landlordName    = '';
  bool   _isLoadingInfo   = true;
  bool   _isSendingImage  = false;
  bool   _isTyping        = false;
  Timer? _typingTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _msgCtrl.addListener(_onTextChanged);
    _initChat();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _setOnlineStatus(false);
    _setTyping(false);
    _typingTimer?.cancel();
    _msgCtrl.removeListener(_onTextChanged);
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _setOnlineStatus(true);
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _setOnlineStatus(false);
      _setTyping(false);
    }
  }

  void _setOnlineStatus(bool isOnline) {
    FirebaseFirestore.instance
        .collection('presence')
        .doc(widget.landlordId)
        .set({
      'isOnline': isOnline,
      'lastSeen': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  void _onTextChanged() {
    final hasText = _msgCtrl.text.trim().isNotEmpty;
    if (hasText && !_isTyping) {
      _isTyping = true;
      _setTyping(true);
    }
    _typingTimer?.cancel();
    _typingTimer = Timer(const Duration(seconds: 2), () {
      if (_isTyping) {
        _isTyping = false;
        _setTyping(false);
      }
    });
  }

  void _setTyping(bool typing) {
    FirebaseFirestore.instance
        .collection('conversations')
        .doc(widget.conversationId)
        .update({
      'typingUsers': typing
          ? FieldValue.arrayUnion([widget.landlordId])
          : FieldValue.arrayRemove([widget.landlordId]),
    }).catchError((_) {});
  }

  Future<void> _initChat() async {
    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(widget.landlordId)
        .get();
    final data = doc.data() as Map<String, dynamic>? ?? {};
    _landlordName = data['name'] ?? 'Landlord';

    _setOnlineStatus(true);
    await _markRead();

    if (mounted) setState(() => _isLoadingInfo = false);
  }

  Future<void> _markRead() async {
    await FirebaseFirestore.instance
        .collection('conversations')
        .doc(widget.conversationId)
        .update({'unreadByLandlord': 0}).catchError((_) {});

    final snap = await FirebaseFirestore.instance
        .collection('conversations')
        .doc(widget.conversationId)
        .collection('messages')
        .where('senderId', isEqualTo: widget.tenantId)
        .where('isRead', isEqualTo: false)
        .get();

    if (snap.docs.isEmpty) return;
    final batch = FirebaseFirestore.instance.batch();
    for (final doc in snap.docs) {
      batch.update(doc.reference, {'isRead': true});
    }
    await batch.commit();
  }

  Future<void> _sendMessage() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty) return;

    _msgCtrl.clear();
    _setTyping(false);
    _isTyping = false;
    _typingTimer?.cancel();

    final batch   = FirebaseFirestore.instance.batch();
    final convRef = FirebaseFirestore.instance
        .collection('conversations')
        .doc(widget.conversationId);
    final msgRef = convRef.collection('messages').doc();

    batch.set(msgRef, {
      'senderId'  : widget.landlordId,
      'senderName': _landlordName,
      'text'      : text,
      'imageUrl'  : '',
      'type'      : 'text',
      'isRead'    : false,
      'createdAt' : FieldValue.serverTimestamp(),
    });

    batch.update(convRef, {
      'lastMessage'    : text,
      'lastMessageTime': FieldValue.serverTimestamp(),
      'unreadByTenant' : FieldValue.increment(1),
    });

    final notifRef =
        FirebaseFirestore.instance.collection('notifications').doc();
    batch.set(notifRef, {
      'userId'        : widget.tenantId,
      'title'         : 'New message from $_landlordName',
      'body'          : text,
      'type'          : 'message',
      'conversationId': widget.conversationId,
      'isRead'        : false,
      'createdAt'     : FieldValue.serverTimestamp(),
    });

    await batch.commit();
    _scrollToBottom();
  }

  Future<void> _sendImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 70,
    );
    if (picked == null) return;

    setState(() => _isSendingImage = true);

    try {
      final file     = File(picked.path);
      final fileName =
          'chat_images/${widget.conversationId}_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final ref = FirebaseStorage.instance.ref().child(fileName);
      await ref.putFile(file);
      final imageUrl = await ref.getDownloadURL();

      final batch   = FirebaseFirestore.instance.batch();
      final convRef = FirebaseFirestore.instance
          .collection('conversations')
          .doc(widget.conversationId);
      final msgRef = convRef.collection('messages').doc();

      batch.set(msgRef, {
        'senderId'  : widget.landlordId,
        'senderName': _landlordName,
        'text'      : '',
        'imageUrl'  : imageUrl,
        'type'      : 'image',
        'isRead'    : false,
        'createdAt' : FieldValue.serverTimestamp(),
      });

      batch.update(convRef, {
        'lastMessage'    : '📷 Image',
        'lastMessageTime': FieldValue.serverTimestamp(),
        'unreadByTenant' : FieldValue.increment(1),
      });

      await batch.commit();
      _scrollToBottom();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Failed to send image: $e'),
          backgroundColor: Colors.red,
        ));
      }
    } finally {
      if (mounted) setState(() => _isSendingImage = false);
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0EEF8),
      appBar: AppBar(
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
        titleSpacing: 0,
        title: _isLoadingInfo
            ? const Text('Loading...',
                style: TextStyle(color: Colors.white))
            : Row(
                children: [
                  _OnlineAvatar(
                    userId: widget.tenantId,
                    imageUrl: widget.tenantImage,
                    name: widget.tenantName,
                    radius: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.tenantName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        _TenantStatusText(
                          conversationId: widget.conversationId,
                          tenantId: widget.tenantId,
                          propertyTitle: widget.propertyTitle,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
        actions: [
          IconButton(
            onPressed: () => _showCallDialog('Voice Call'),
            icon: const Icon(Icons.call_outlined),
          ),
          IconButton(
            onPressed: () => _showCallDialog('Video Call'),
            icon: const Icon(Icons.videocam_outlined),
          ),
        ],
      ),
      body: _isLoadingInfo
          ? const Center(
              child:
                  CircularProgressIndicator(color: Colors.deepPurple))
          : Column(
              children: [
                Expanded(
                  child: StreamBuilder<QuerySnapshot>(
                    stream: FirebaseFirestore.instance
                        .collection('conversations')
                        .doc(widget.conversationId)
                        .collection('messages')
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
                        return _buildEmptyChat();
                      }

                      _scrollToBottom();

                      // Real-time mark tenant messages as read
                      final unread = snapshot.data!.docs.where((doc) {
                        final d = doc.data() as Map<String, dynamic>;
                        return d['senderId'] == widget.tenantId &&
                            d['isRead'] == false;
                      }).toList();

                      if (unread.isNotEmpty) {
                        final b = FirebaseFirestore.instance.batch();
                        for (final doc in unread) {
                          b.update(doc.reference, {'isRead': true});
                        }
                        b.update(
                          FirebaseFirestore.instance
                              .collection('conversations')
                              .doc(widget.conversationId),
                          {'unreadByLandlord': 0},
                        );
                        b.commit();
                      }

                      final docs = snapshot.data!.docs;

                      return ListView.builder(
                        controller: _scrollCtrl,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 16),
                        itemCount: docs.length,
                        itemBuilder: (context, index) {
                          final data = docs[index].data()
                                  as Map<String, dynamic>? ??
                              {};
                          final isMe =
                              data['senderId'] == widget.landlordId;
                          final isImage = data['type'] == 'image';

                          bool showDate = index == 0;
                          if (!showDate && index > 0) {
                            final prev = docs[index - 1].data()
                                    as Map<String, dynamic>? ??
                                {};
                            final pt = prev['createdAt'];
                            final ct = data['createdAt'];
                            if (pt is Timestamp && ct is Timestamp) {
                              final p = pt.toDate();
                              final c = ct.toDate();
                              if (p.day != c.day ||
                                  p.month != c.month ||
                                  p.year != c.year) {
                                showDate = true;
                              }
                            }
                          }

                          return Column(
                            children: [
                              if (showDate)
                                _DateSeparator(
                                    timestamp: data['createdAt']),
                              isImage
                                  ? _ImageBubble(
                                      data: data, isMe: isMe)
                                  : _MessageBubble(
                                      data: data, isMe: isMe),
                            ],
                          );
                        },
                      );
                    },
                  ),
                ),

                _TenantTypingBubble(
                  conversationId: widget.conversationId,
                  tenantId: widget.tenantId,
                ),

                if (_isSendingImage)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    color: Colors.white,
                    child: Row(
                      children: [
                        const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.deepPurple,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Sending image...',
                          style: TextStyle(
                              color: Colors.grey.shade600,
                              fontSize: 12),
                        ),
                      ],
                    ),
                  ),

                _buildInputBar(),
              ],
            ),
    );
  }

  Widget _buildInputBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 24),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.grey.shade200,
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: _isSendingImage ? null : _sendImage,
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.deepPurple.shade50,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.image_outlined,
                color: _isSendingImage
                    ? Colors.grey
                    : Colors.deepPurple,
                size: 22,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(24),
              ),
              child: TextField(
                controller: _msgCtrl,
                focusNode: _focusNode,
                maxLines: 4,
                minLines: 1,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: 'Type a message...',
                  hintStyle:
                      TextStyle(color: Colors.grey, fontSize: 14),
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(
                      horizontal: 16, vertical: 10),
                ),
                onSubmitted: (_) => _sendMessage(),
              ),
            ),
          ),
          const SizedBox(width: 10),
          GestureDetector(
            onTap: _sendMessage,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: const BoxDecoration(
                color: Colors.deepPurple,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.send_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyChat() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.deepPurple.shade50,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.chat_outlined,
                size: 50, color: Colors.deepPurple),
          ),
          const SizedBox(height: 16),
          const Text(
            'No messages yet',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Colors.black54,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Reply to ${widget.tenantName}',
            style: const TextStyle(color: Colors.grey, fontSize: 13),
          ),
        ],
      ),
    );
  }

  void _showCallDialog(String callType) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(callType),
        content:
            Text('Starting $callType with ${widget.tenantName}...'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.deepPurple,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Call'),
          ),
        ],
      ),
    );
  }
}

// =====================================================================
// TENANT STATUS TEXT
// =====================================================================
class _TenantStatusText extends StatelessWidget {
  final String conversationId;
  final String tenantId;
  final String propertyTitle;

  const _TenantStatusText({
    required this.conversationId,
    required this.tenantId,
    required this.propertyTitle,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream: conversationId.isNotEmpty
          ? FirebaseFirestore.instance
              .collection('conversations')
              .doc(conversationId)
              .snapshots()
          : const Stream.empty(),
      builder: (context, convSnap) {
        final convData =
            convSnap.data?.data() as Map<String, dynamic>?;
        final typingUsers = convData?['typingUsers'] as List? ?? [];
        final isTyping = typingUsers.contains(tenantId);

        if (isTyping) {
          return Row(
            children: [
              const Text(
                'typing...',
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.white70,
                  fontStyle: FontStyle.italic,
                ),
              ),
              const SizedBox(width: 4),
              _TypingDots(color: Colors.white70),
            ],
          );
        }

        return StreamBuilder<DocumentSnapshot>(
          stream: tenantId.isNotEmpty
              ? FirebaseFirestore.instance
                  .collection('presence')
                  .doc(tenantId)
                  .snapshots()
              : const Stream.empty(),
          builder: (context, presSnap) {
            final presData =
                presSnap.data?.data() as Map<String, dynamic>?;
            final isOnline = presData?['isOnline'] == true;
            final lastSeen = presData?['lastSeen'] != null
                ? (presData!['lastSeen'] as Timestamp).toDate()
                : null;

            if (isOnline) {
              return const Text('Online',
                  style: TextStyle(
                      fontSize: 11, color: Colors.greenAccent));
            }
            if (lastSeen != null) {
              return Text(
                'Last seen ${_fmt(lastSeen)}',
                style:
                    const TextStyle(fontSize: 11, color: Colors.white60),
              );
            }
            return Text(
              propertyTitle,
              style:
                  const TextStyle(fontSize: 11, color: Colors.white70),
              overflow: TextOverflow.ellipsis,
            );
          },
        );
      },
    );
  }

  String _fmt(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1)  return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24)   return '${diff.inHours}h ago';
    return '${dt.day}/${dt.month}/${dt.year}';
  }
}

// =====================================================================
// TENANT TYPING BUBBLE
// =====================================================================
class _TenantTypingBubble extends StatelessWidget {
  final String conversationId;
  final String tenantId;

  const _TenantTypingBubble({
    required this.conversationId,
    required this.tenantId,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream: conversationId.isNotEmpty
          ? FirebaseFirestore.instance
              .collection('conversations')
              .doc(conversationId)
              .snapshots()
          : const Stream.empty(),
      builder: (context, snap) {
        final data = snap.data?.data() as Map<String, dynamic>?;
        final typingUsers = data?['typingUsers'] as List? ?? [];
        final isTyping = typingUsers.contains(tenantId);

        if (!isTyping) return const SizedBox.shrink();

        return Align(
          alignment: Alignment.centerLeft,
          child: Container(
            margin: const EdgeInsets.only(left: 16, bottom: 8),
            padding: const EdgeInsets.symmetric(
                horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.shade200,
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: _TypingDots(),
          ),
        );
      },
    );
  }
}

// =====================================================================
// TYPING OR LAST MESSAGE
// =====================================================================
class _TypingOrLastMessage extends StatelessWidget {
  final String conversationId;
  final String tenantId;
  final String lastMessage;
  final bool   isUnread;

  const _TypingOrLastMessage({
    required this.conversationId,
    required this.tenantId,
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
        final data = snap.data?.data() as Map<String, dynamic>?;
        final typingUsers = data?['typingUsers'] as List? ?? [];
        final isTyping = typingUsers.contains(tenantId);

        if (isTyping) {
          return Row(
            children: [
              Text(
                'typing',
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.deepPurple.shade400,
                  fontStyle: FontStyle.italic,
                ),
              ),
              const SizedBox(width: 4),
              _TypingDots(),
            ],
          );
        }

        return Text(
          lastMessage,
          style: TextStyle(
            fontSize: 13,
            color: isUnread ? Colors.black87 : Colors.grey,
            fontWeight:
                isUnread ? FontWeight.w500 : FontWeight.normal,
          ),
          overflow: TextOverflow.ellipsis,
        );
      },
    );
  }
}

// =====================================================================
// ONLINE AVATAR
// =====================================================================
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
        final data = snap.data?.data() as Map<String, dynamic>?;
        final isOnline = data?['isOnline'] == true;

        return Stack(
          children: [
            CircleAvatar(
              radius: radius,
              backgroundColor: Colors.deepPurple.shade100,
              backgroundImage:
                  imageUrl.isNotEmpty ? NetworkImage(imageUrl) : null,
              child: imageUrl.isEmpty
                  ? Text(
                      name.isNotEmpty ? name[0].toUpperCase() : '?',
                      style: TextStyle(
                        color: Colors.deepPurple,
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
                  width: 11,
                  height: 11,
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

// =====================================================================
// ANIMATED TYPING DOTS
// =====================================================================
class _TypingDots extends StatefulWidget {
  final Color color;
  const _TypingDots({this.color = Colors.grey});

  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            final delay    = i * 0.33;
            final progress =
                ((_ctrl.value - delay) % 1.0 + 1.0) % 1.0;
            final opacity  = progress < 0.5
                ? progress * 2
                : (1.0 - progress) * 2;
            return Container(
              width: 6,
              height: 6,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(
                color: widget.color
                    .withOpacity(opacity.clamp(0.2, 1.0)),
                shape: BoxShape.circle,
              ),
            );
          }),
        );
      },
    );
  }
}

// =====================================================================
// TEXT MESSAGE BUBBLE
// =====================================================================
class _MessageBubble extends StatelessWidget {
  final Map<String, dynamic> data;
  final bool isMe;

  const _MessageBubble({required this.data, required this.isMe});

  @override
  Widget build(BuildContext context) {
    final text   = data['text']   ?? '';
    final isRead = data['isRead'] ?? false;
    final timeStr = _formatTime(data['createdAt']);

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.72,
        ),
        padding: const EdgeInsets.symmetric(
            horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isMe ? Colors.deepPurple : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: isMe
                ? const Radius.circular(18)
                : const Radius.circular(4),
            bottomRight: isMe
                ? const Radius.circular(4)
                : const Radius.circular(18),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.shade200,
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              text,
              style: TextStyle(
                fontSize: 14,
                color: isMe ? Colors.white : Colors.black87,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  timeStr,
                  style: TextStyle(
                    fontSize: 10,
                    color: isMe ? Colors.white60 : Colors.grey,
                  ),
                ),
                if (isMe) ...[
                  const SizedBox(width: 4),
                  Icon(
                    isRead
                        ? Icons.done_all_rounded
                        : Icons.done_rounded,
                    size: 14,
                    color: isRead
                        ? Colors.lightBlueAccent
                        : Colors.white60,
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatTime(dynamic ts) {
    if (ts == null || ts is! Timestamp) return '';
    final dt = ts.toDate();
    return '${dt.hour.toString().padLeft(2, '0')}:'
        '${dt.minute.toString().padLeft(2, '0')}';
  }
}

// =====================================================================
// IMAGE MESSAGE BUBBLE
// =====================================================================
class _ImageBubble extends StatelessWidget {
  final Map<String, dynamic> data;
  final bool isMe;

  const _ImageBubble({required this.data, required this.isMe});

  @override
  Widget build(BuildContext context) {
    final imageUrl = data['imageUrl'] ?? '';
    final isRead   = data['isRead']   ?? false;
    final timeStr  = _formatTime(data['createdAt']);

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.65,
        ),
        child: Stack(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(18),
                topRight: const Radius.circular(18),
                bottomLeft: isMe
                    ? const Radius.circular(18)
                    : const Radius.circular(4),
                bottomRight: isMe
                    ? const Radius.circular(4)
                    : const Radius.circular(18),
              ),
              child: GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        _FullScreenImage(imageUrl: imageUrl),
                  ),
                ),
                child: Image.network(
                  imageUrl,
                  fit: BoxFit.cover,
                  width: double.infinity,
                  loadingBuilder: (ctx, child, prog) {
                    if (prog == null) return child;
                    return Container(
                      width: double.infinity,
                      height: 180,
                      color: Colors.grey.shade200,
                      child: const Center(
                        child: CircularProgressIndicator(
                          color: Colors.deepPurple,
                          strokeWidth: 2,
                        ),
                      ),
                    );
                  },
                  errorBuilder: (_, __, ___) => Container(
                    width: double.infinity,
                    height: 120,
                    color: Colors.grey.shade200,
                    child: const Icon(Icons.broken_image,
                        color: Colors.grey, size: 40),
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: 8,
              right: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.black45,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(timeStr,
                        style: const TextStyle(
                            color: Colors.white, fontSize: 10)),
                    if (isMe) ...[
                      const SizedBox(width: 4),
                      Icon(
                        isRead
                            ? Icons.done_all_rounded
                            : Icons.done_rounded,
                        size: 12,
                        color: isRead
                            ? Colors.lightBlueAccent
                            : Colors.white60,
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

  String _formatTime(dynamic ts) {
    if (ts == null || ts is! Timestamp) return '';
    final dt = ts.toDate();
    return '${dt.hour.toString().padLeft(2, '0')}:'
        '${dt.minute.toString().padLeft(2, '0')}';
  }
}

// =====================================================================
// DATE SEPARATOR
// =====================================================================
class _DateSeparator extends StatelessWidget {
  final dynamic timestamp;
  const _DateSeparator({this.timestamp});

  @override
  Widget build(BuildContext context) {
    if (timestamp == null || timestamp is! Timestamp) {
      return const SizedBox.shrink();
    }

    final dt  = (timestamp as Timestamp).toDate();
    final now = DateTime.now();
    String label;

    if (dt.day == now.day &&
        dt.month == now.month &&
        dt.year == now.year) {
      label = 'Today';
    } else if (dt.day == now.day - 1 &&
        dt.month == now.month &&
        dt.year == now.year) {
      label = 'Yesterday';
    } else {
      label = '${dt.day}/${dt.month}/${dt.year}';
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Expanded(child: Divider(color: Colors.grey.shade300)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.grey.shade200,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                label,
                style: TextStyle(
                    fontSize: 11, color: Colors.grey.shade600),
              ),
            ),
          ),
          Expanded(child: Divider(color: Colors.grey.shade300)),
        ],
      ),
    );
  }
}

// =====================================================================
// FULL SCREEN IMAGE VIEWER
// =====================================================================
class _FullScreenImage extends StatelessWidget {
  final String imageUrl;
  const _FullScreenImage({required this.imageUrl});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
      ),
      body: Center(
        child: InteractiveViewer(
          minScale: 0.5,
          maxScale: 4.0,
          child: Image.network(
            imageUrl,
            fit: BoxFit.contain,
            loadingBuilder: (ctx, child, prog) {
              if (prog == null) return child;
              return const Center(
                child: CircularProgressIndicator(color: Colors.white),
              );
            },
          ),
        ),
      ),
    );
  }
}

// =====================================================================
// EMPTY STATE WIDGET
// =====================================================================
class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String   title;
  final String   subtitle;

  const _EmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.deepPurple.shade50,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 50, color: Colors.deepPurple),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Colors.black54,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: const TextStyle(color: Colors.grey, fontSize: 13),
          ),
        ],
      ),
    );
  }
}