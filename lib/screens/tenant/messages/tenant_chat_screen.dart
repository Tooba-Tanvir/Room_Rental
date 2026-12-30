// =============================================================================
//  tenant_chat_screen.dart
//  WhatsApp-style Chat Screen for Tenant
//  Features:
//    • Real-time messaging (Firestore)
//    • Image sharing (Firebase Storage)
//    • Typing indicators
//    • Read receipts (single ✓ / double ✓✓)
//    • Online / Last seen status
//    • Date separators
//    • WebRTC Voice & Video Call via flutter_webrtc + cloud signaling
//
//  pubspec.yaml dependencies needed:
//    flutter_webrtc: ^0.9.47
//    cloud_firestore: ^4.x
//    firebase_storage: ^11.x
//    image_picker: ^1.x
// =============================================================================

import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

// =============================================================================
//  CONSTANTS
// =============================================================================
const Color _kPurple     = Color(0xFF6C4EF6);
const Color _kPurpleDeep = Color(0xFF4B2ECC);
const Color _kBg         = Color(0xFFF0EEF8);
const Color _kBorder     = Color(0xFFE8E6F0);
const Color _kGrey       = Color(0xFF9E9E9E);
const Color _kDark       = Color(0xFF1A1A2E);

// =============================================================================
//  TENANT CHAT SCREEN
// =============================================================================
class TenantChatScreen extends StatefulWidget {
  final String landlordId;
  final String propertyId;
  final String propertyTitle;

  const TenantChatScreen({
    Key? key,
    required this.landlordId,
    required this.propertyId,
    required this.propertyTitle,
  }) : super(key: key);

  @override
  State<TenantChatScreen> createState() => _TenantChatScreenState();
}

class _TenantChatScreenState extends State<TenantChatScreen>
    with WidgetsBindingObserver {
  // Controllers
  final TextEditingController _msgCtrl    = TextEditingController();
  final ScrollController       _scrollCtrl = ScrollController();
  final FocusNode              _focusNode  = FocusNode();

  // State
  String _convId       = '';
  String _tenantId     = '';
  String _tenantName   = '';
  String _tenantImage  = '';
  String _landlordName  = '';
  String _landlordImage = '';
  bool   _isLoadingInfo  = true;
  bool   _isSendingImage = false;
  bool   _isTyping       = false;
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
    _setOnline(false);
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
    if (state == AppLifecycleState.resumed) _setOnline(true);
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _setOnline(false);
      _setTyping(false);
    }
  }

  // ── Online presence ─────────────────────────────────────────────────────
  void _setOnline(bool v) {
    if (_tenantId.isEmpty) return;
    FirebaseFirestore.instance
        .collection('presence')
        .doc(_tenantId)
        .set({'isOnline': v, 'lastSeen': FieldValue.serverTimestamp()},
            SetOptions(merge: true));
  }

  // ── Typing indicator ────────────────────────────────────────────────────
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
    if (_convId.isEmpty || _tenantId.isEmpty) return;
    FirebaseFirestore.instance
        .collection('conversations')
        .doc(_convId)
        .update({
      'typingUsers': typing
          ? FieldValue.arrayUnion([_tenantId])
          : FieldValue.arrayRemove([_tenantId]),
    }).catchError((_) {});
  }

  // ── Init chat ────────────────────────────────────────────────────────────
  Future<void> _initChat() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    _tenantId = uid;

    final ids = [_tenantId, widget.landlordId]..sort();
    _convId   = '${ids[0]}_${ids[1]}_${widget.propertyId}';

    final tDoc = await FirebaseFirestore.instance
        .collection('users').doc(_tenantId).get();
    final tData = tDoc.data() as Map<String, dynamic>? ?? {};
    _tenantName  = tData['name']         ?? 'Tenant';
    _tenantImage = tData['profileImage'] ?? '';

    final lDoc = await FirebaseFirestore.instance
        .collection('users').doc(widget.landlordId).get();
    final lData = lDoc.data() as Map<String, dynamic>? ?? {};
    _landlordName  = lData['name']         ?? 'Landlord';
    _landlordImage = lData['profileImage'] ?? '';

    await FirebaseFirestore.instance
        .collection('conversations')
        .doc(_convId)
        .set({
      'tenantId'      : _tenantId,
      'tenantName'    : _tenantName,
      'tenantImage'   : _tenantImage,
      'landlordId'    : widget.landlordId,
      'landlordName'  : _landlordName,
      'landlordImage' : _landlordImage,
      'propertyId'    : widget.propertyId,
      'propertyTitle' : widget.propertyTitle,
      'lastMessage'   : '',
      'lastMessageTime': FieldValue.serverTimestamp(),
      'unreadByTenant'  : 0,
      'unreadByLandlord': 0,
      'typingUsers'   : [],
    }, SetOptions(merge: true));

    _setOnline(true);
    await _markRead();

    if (mounted) setState(() => _isLoadingInfo = false);
  }

  // ── Mark messages read ───────────────────────────────────────────────────
  Future<void> _markRead() async {
    if (_convId.isEmpty) return;
    await FirebaseFirestore.instance
        .collection('conversations')
        .doc(_convId)
        .update({'unreadByTenant': 0}).catchError((_) {});

    final snap = await FirebaseFirestore.instance
        .collection('conversations')
        .doc(_convId)
        .collection('messages')
        .where('senderId', isEqualTo: widget.landlordId)
        .where('isRead',   isEqualTo: false)
        .get();

    if (snap.docs.isEmpty) return;
    final batch = FirebaseFirestore.instance.batch();
    for (final doc in snap.docs) {
      batch.update(doc.reference, {'isRead': true});
    }
    await batch.commit();
  }

  // ── Send text ────────────────────────────────────────────────────────────
  Future<void> _sendMessage() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty || _convId.isEmpty) return;

    _msgCtrl.clear();
    _setTyping(false);
    _isTyping = false;
    _typingTimer?.cancel();

    final batch  = FirebaseFirestore.instance.batch();
    final msgRef = FirebaseFirestore.instance
        .collection('conversations')
        .doc(_convId)
        .collection('messages')
        .doc();

    batch.set(msgRef, {
      'senderId'  : _tenantId,
      'senderName': _tenantName,
      'text'      : text,
      'imageUrl'  : '',
      'type'      : 'text',
      'isRead'    : false,
      'createdAt' : FieldValue.serverTimestamp(),
    });

    batch.update(
      FirebaseFirestore.instance.collection('conversations').doc(_convId),
      {
        'lastMessage'     : text,
        'lastMessageTime' : FieldValue.serverTimestamp(),
        'unreadByLandlord': FieldValue.increment(1),
      },
    );

    final notifRef =
        FirebaseFirestore.instance.collection('notifications').doc();
    batch.set(notifRef, {
      'userId'        : widget.landlordId,
      'title'         : 'New message from $_tenantName',
      'body'          : text,
      'type'          : 'message',
      'conversationId': _convId,
      'isRead'        : false,
      'createdAt'     : FieldValue.serverTimestamp(),
    });

    await batch.commit();
    _scrollToBottom();
  }

  // ── Send image ───────────────────────────────────────────────────────────
  Future<void> _sendImage() async {
    final picker = ImagePicker();
    final picked =
        await picker.pickImage(source: ImageSource.gallery, imageQuality: 70);
    if (picked == null) return;

    setState(() => _isSendingImage = true);
    try {
      final file     = File(picked.path);
      final fileName =
          'chat_images/${_convId}_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final ref      = FirebaseStorage.instance.ref().child(fileName);
      await ref.putFile(file);
      final imageUrl = await ref.getDownloadURL();

      final batch  = FirebaseFirestore.instance.batch();
      final msgRef = FirebaseFirestore.instance
          .collection('conversations')
          .doc(_convId)
          .collection('messages')
          .doc();

      batch.set(msgRef, {
        'senderId'  : _tenantId,
        'senderName': _tenantName,
        'text'      : '',
        'imageUrl'  : imageUrl,
        'type'      : 'image',
        'isRead'    : false,
        'createdAt' : FieldValue.serverTimestamp(),
      });

      batch.update(
        FirebaseFirestore.instance.collection('conversations').doc(_convId),
        {
          'lastMessage'     : '📷 Image',
          'lastMessageTime' : FieldValue.serverTimestamp(),
          'unreadByLandlord': FieldValue.increment(1),
        },
      );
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

  // ── Start WebRTC call ────────────────────────────────────────────────────
  void _startCall({required bool isVideo}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => WebRTCCallScreen(
          conversationId: _convId,
          localUserId   : _tenantId,
          remoteUserId  : widget.landlordId,
          remoteName    : _landlordName,
          remoteImage   : _landlordImage,
          isVideo       : isVideo,
          isCaller      : true,
        ),
      ),
    );
  }

  // ── BUILD ────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBg,
      appBar: _buildAppBar(),
      body: _isLoadingInfo
          ? const Center(child: CircularProgressIndicator(color: _kPurple))
          : Column(
              children: [
                Expanded(child: _buildMessageList()),
                _LandlordTypingBubble(
                    conversationId: _convId, landlordId: widget.landlordId),
                if (_isSendingImage) _buildSendingIndicator(),
                _buildInputBar(),
              ],
            ),
    );
  }

  // ── AppBar ───────────────────────────────────────────────────────────────
  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: _kPurple,
      foregroundColor: Colors.white,
      elevation: 0,
      titleSpacing: 0,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
        onPressed: () => Navigator.pop(context),
      ),
      title: _isLoadingInfo
          ? const Text('Loading...',
              style: TextStyle(color: Colors.white))
          : Row(
              children: [
                _OnlineAvatar(
                  userId  : widget.landlordId,
                  imageUrl: _landlordImage,
                  name    : _landlordName,
                  radius  : 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _landlordName,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      _StatusSubtitle(
                        conversationId: _convId,
                        landlordId    : widget.landlordId,
                        propertyTitle : widget.propertyTitle,
                      ),
                    ],
                  ),
                ),
              ],
            ),
      actions: [
        // Voice call
        IconButton(
          tooltip : 'Voice Call',
          onPressed: _isLoadingInfo ? null : () => _startCall(isVideo: false),
          icon: const Icon(Icons.call_outlined, color: Colors.white),
        ),
        // Video call
        IconButton(
          tooltip : 'Video Call',
          onPressed: _isLoadingInfo ? null : () => _startCall(isVideo: true),
          icon: const Icon(Icons.videocam_outlined, color: Colors.white),
        ),
      ],
    );
  }

  // ── Message list ─────────────────────────────────────────────────────────
  Widget _buildMessageList() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('conversations')
          .doc(_convId)
          .collection('messages')
          .orderBy('createdAt', descending: false)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
              child: CircularProgressIndicator(color: _kPurple));
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return _buildEmptyChat();
        }

        final docs = snapshot.data!.docs;

        // Mark unread
        final unread = docs.where((doc) {
          final d = doc.data() as Map<String, dynamic>;
          return d['senderId'] == widget.landlordId && d['isRead'] == false;
        }).toList();
        if (unread.isNotEmpty) {
          final b = FirebaseFirestore.instance.batch();
          for (final doc in unread) {
            b.update(doc.reference, {'isRead': true});
          }
          b.update(
            FirebaseFirestore.instance
                .collection('conversations')
                .doc(_convId),
            {'unreadByTenant': 0},
          );
          b.commit();
        }

        _scrollToBottom();

        return ListView.builder(
          controller  : _scrollCtrl,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
          itemCount   : docs.length,
          itemBuilder : (context, index) {
            final data  = docs[index].data() as Map<String, dynamic>? ?? {};
            final isMe  = data['senderId'] == _tenantId;
            final isImg = data['type'] == 'image';

            // Date separator logic
            bool showDate = index == 0;
            if (!showDate && index > 0) {
              final prev = docs[index - 1].data() as Map<String, dynamic>? ?? {};
              final pt   = prev['createdAt'];
              final ct   = data['createdAt'];
              if (pt is Timestamp && ct is Timestamp) {
                final p = pt.toDate();
                final c = ct.toDate();
                if (p.day != c.day || p.month != c.month || p.year != c.year) {
                  showDate = true;
                }
              }
            }

            return Column(
              children: [
                if (showDate)
                  _DateSeparator(timestamp: data['createdAt']),
                isImg
                    ? _ImageBubble(data: data, isMe: isMe)
                    : _MessageBubble(data: data, isMe: isMe),
              ],
            );
          },
        );
      },
    );
  }

  // ── Empty chat ───────────────────────────────────────────────────────────
  Widget _buildEmptyChat() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: _kPurple.withOpacity(0.08),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.chat_outlined, size: 52, color: _kPurple),
          ),
          const SizedBox(height: 16),
          const Text('No messages yet',
              style: TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w600, color: _kDark)),
          const SizedBox(height: 6),
          Text('Say hello to $_landlordName!',
              style: TextStyle(color: _kGrey, fontSize: 13)),
        ],
      ),
    );
  }

  // ── Sending indicator ────────────────────────────────────────────────────
  Widget _buildSendingIndicator() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: Colors.white,
      child: Row(
        children: [
          SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(
                strokeWidth: 2, color: _kPurple),
          ),
          const SizedBox(width: 10),
          Text('Sending image...',
              style: TextStyle(color: _kGrey, fontSize: 12)),
        ],
      ),
    );
  }

  // ── Input bar ────────────────────────────────────────────────────────────
  Widget _buildInputBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 26),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
              color: Colors.grey.shade200,
              blurRadius: 8,
              offset: const Offset(0, -2))
        ],
      ),
      child: Row(
        children: [
          // Image picker
          GestureDetector(
            onTap: _isSendingImage ? null : _sendImage,
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _kPurple.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.image_outlined,
                  color: _isSendingImage ? _kGrey : _kPurple, size: 22),
            ),
          ),
          const SizedBox(width: 10),

          // Text field
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: _kBg,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: _kBorder),
              ),
              child: TextField(
                controller        : _msgCtrl,
                focusNode         : _focusNode,
                maxLines          : 4,
                minLines          : 1,
                textCapitalization: TextCapitalization.sentences,
                style: const TextStyle(fontSize: 14, color: _kDark),
                decoration: InputDecoration(
                  hintText: 'Type a message...',
                  hintStyle: TextStyle(color: _kGrey, fontSize: 14),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 10),
                ),
                onSubmitted: (_) => _sendMessage(),
              ),
            ),
          ),
          const SizedBox(width: 10),

          // Send button
          GestureDetector(
            onTap: _sendMessage,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: const BoxDecoration(
                  color: _kPurple, shape: BoxShape.circle),
              child: const Icon(Icons.send_rounded,
                  color: Colors.white, size: 20),
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
//  STATUS SUBTITLE — typing... / Online / Last seen / property title
// =============================================================================
class _StatusSubtitle extends StatelessWidget {
  final String conversationId;
  final String landlordId;
  final String propertyTitle;

  const _StatusSubtitle({
    required this.conversationId,
    required this.landlordId,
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
        final d           = convSnap.data?.data() as Map<String, dynamic>?;
        final typingUsers = d?['typingUsers'] as List? ?? [];
        final isTyping    = typingUsers.contains(landlordId);

        if (isTyping) {
          return const Text('typing...',
              style: TextStyle(
                  fontSize: 11,
                  color: Colors.white70,
                  fontStyle: FontStyle.italic));
        }

        return StreamBuilder<DocumentSnapshot>(
          stream: landlordId.isNotEmpty
              ? FirebaseFirestore.instance
                  .collection('presence')
                  .doc(landlordId)
                  .snapshots()
              : const Stream.empty(),
          builder: (context, presSnap) {
            final pd       = presSnap.data?.data() as Map<String, dynamic>?;
            final isOnline = pd?['isOnline'] == true;
            final lastSeen = pd?['lastSeen'] != null
                ? (pd!['lastSeen'] as Timestamp).toDate()
                : null;

            if (isOnline) {
              return const Text('Online',
                  style: TextStyle(fontSize: 11, color: Colors.greenAccent));
            }
            if (lastSeen != null) {
              return Text('Last seen ${_fmt(lastSeen)}',
                  style: const TextStyle(
                      fontSize: 11, color: Colors.white60));
            }
            return Text(propertyTitle,
                style: const TextStyle(fontSize: 11, color: Colors.white70),
                overflow: TextOverflow.ellipsis);
          },
        );
      },
    );
  }

  String _fmt(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${dt.day}/${dt.month}/${dt.year}';
  }
}

// =============================================================================
//  LANDLORD TYPING BUBBLE
// =============================================================================
class _LandlordTypingBubble extends StatelessWidget {
  final String conversationId;
  final String landlordId;

  const _LandlordTypingBubble({
    required this.conversationId,
    required this.landlordId,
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
        final d           = snap.data?.data() as Map<String, dynamic>?;
        final typingUsers = d?['typingUsers'] as List? ?? [];
        final isTyping    = typingUsers.contains(landlordId);

        if (!isTyping) return const SizedBox.shrink();

        return Align(
          alignment: Alignment.centerLeft,
          child: Container(
            margin : const EdgeInsets.only(left: 16, bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color        : Colors.white,
              borderRadius : BorderRadius.circular(16),
              boxShadow    : [
                BoxShadow(
                    color: Colors.grey.shade200,
                    blurRadius: 4,
                    offset: const Offset(0, 2))
              ],
            ),
            child: _TypingDots(),
          ),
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
              radius          : radius,
              backgroundColor : _kPurple.withOpacity(0.15),
              backgroundImage :
                  imageUrl.isNotEmpty ? NetworkImage(imageUrl) : null,
              child: imageUrl.isEmpty
                  ? Text(
                      name.isNotEmpty ? name[0].toUpperCase() : '?',
                      style: TextStyle(
                        color      : _kPurple,
                        fontWeight : FontWeight.bold,
                        fontSize   : radius * 0.65,
                      ),
                    )
                  : null,
            ),
            if (isOnline)
              Positioned(
                right  : 1,
                bottom : 1,
                child  : Container(
                  width      : 12,
                  height     : 12,
                  decoration : BoxDecoration(
                    color  : Colors.green,
                    shape  : BoxShape.circle,
                    border : Border.all(color: Colors.white, width: 2),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

// =============================================================================
//  ANIMATED TYPING DOTS
// =============================================================================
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
        vsync: this, duration: const Duration(milliseconds: 900))
      ..repeat();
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
            final progress = ((_ctrl.value - delay) % 1.0 + 1.0) % 1.0;
            final opacity  =
                progress < 0.5 ? progress * 2 : (1.0 - progress) * 2;
            return Container(
              width  : 6,
              height : 6,
              margin : const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(
                color : widget.color.withOpacity(opacity.clamp(0.2, 1.0)),
                shape : BoxShape.circle,
              ),
            );
          }),
        );
      },
    );
  }
}

// =============================================================================
//  TEXT MESSAGE BUBBLE
// =============================================================================
class _MessageBubble extends StatelessWidget {
  final Map<String, dynamic> data;
  final bool                 isMe;

  const _MessageBubble({required this.data, required this.isMe});

  @override
  Widget build(BuildContext context) {
    final text    = data['text']   ?? '';
    final isRead  = data['isRead'] ?? false;
    final timeStr = _fmtTime(data['createdAt']);

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        constraints:
            BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.72),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isMe ? _kPurple : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft     : const Radius.circular(18),
            topRight    : const Radius.circular(18),
            bottomLeft  : isMe ? const Radius.circular(18) : const Radius.circular(4),
            bottomRight : isMe ? const Radius.circular(4)  : const Radius.circular(18),
          ),
          boxShadow: [
            BoxShadow(
                color: Colors.grey.shade200,
                blurRadius: 4,
                offset: const Offset(0, 2))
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
                  height: 1.4),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(timeStr,
                    style: TextStyle(
                        fontSize: 10,
                        color: isMe ? Colors.white60 : _kGrey)),
                if (isMe) ...[
                  const SizedBox(width: 4),
                  Icon(
                    isRead
                        ? Icons.done_all_rounded
                        : Icons.done_rounded,
                    size  : 14,
                    color : isRead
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

  String _fmtTime(dynamic ts) {
    if (ts == null || ts is! Timestamp) return '';
    final dt = ts.toDate();
    return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }
}

// =============================================================================
//  IMAGE MESSAGE BUBBLE
// =============================================================================
class _ImageBubble extends StatelessWidget {
  final Map<String, dynamic> data;
  final bool                 isMe;

  const _ImageBubble({required this.data, required this.isMe});

  @override
  Widget build(BuildContext context) {
    final imageUrl = data['imageUrl'] ?? '';
    final isRead   = data['isRead']   ?? false;
    final timeStr  = _fmtTime(data['createdAt']);

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin     : const EdgeInsets.only(bottom: 6),
        constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.65),
        child: Stack(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.only(
                topLeft    : const Radius.circular(18),
                topRight   : const Radius.circular(18),
                bottomLeft : isMe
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
                          _FullScreenImage(imageUrl: imageUrl)),
                ),
                child: Image.network(
                  imageUrl,
                  fit  : BoxFit.cover,
                  width: double.infinity,
                  loadingBuilder: (ctx, child, prog) {
                    if (prog == null) return child;
                    return Container(
                      width: double.infinity,
                      height: 180,
                      color: Colors.grey.shade200,
                      child: const Center(
                          child: CircularProgressIndicator(
                              color: _kPurple, strokeWidth: 2)),
                    );
                  },
                  errorBuilder: (_, __, ___) => Container(
                    width : double.infinity,
                    height: 120,
                    color : Colors.grey.shade200,
                    child : const Icon(Icons.broken_image,
                        color: Colors.grey, size: 40),
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: 8,
              right : 10,
              child : Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color        : Colors.black45,
                  borderRadius : BorderRadius.circular(10),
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
                        size  : 12,
                        color : isRead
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

  String _fmtTime(dynamic ts) {
    if (ts == null || ts is! Timestamp) return '';
    final dt = ts.toDate();
    return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }
}

// =============================================================================
//  DATE SEPARATOR
// =============================================================================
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
    if (dt.day == now.day && dt.month == now.month && dt.year == now.year) {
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
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color        : Colors.grey.shade200,
                borderRadius : BorderRadius.circular(12),
              ),
              child: Text(label,
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
            ),
          ),
          Expanded(child: Divider(color: Colors.grey.shade300)),
        ],
      ),
    );
  }
}

// =============================================================================
//  FULL SCREEN IMAGE VIEWER
// =============================================================================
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
          child: Image.network(imageUrl, fit: BoxFit.contain,
              loadingBuilder: (ctx, child, prog) {
            if (prog == null) return child;
            return const Center(
                child:
                    CircularProgressIndicator(color: Colors.white));
          }),
        ),
      ),
    );
  }
}

// =============================================================================
//  ██╗    ██╗███████╗██████╗ ██████╗ ████████╗ ██████╗
//  ██║    ██║██╔════╝██╔══██╗██╔══██╗╚══██╔══╝██╔════╝
//  ██║ █╗ ██║█████╗  ██████╔╝██████╔╝   ██║   ██║
//  ██║███╗██║██╔══╝  ██╔══██╗██╔══██╗   ██║   ██║
//  ╚███╔███╔╝███████╗██████╔╝██║  ██║   ██║   ╚██████╗
//   ╚══╝╚══╝ ╚══════╝╚═════╝ ╚═╝  ╚═╝   ╚═╝    ╚═════╝
//
//  WebRTC Call Screen  (flutter_webrtc package)
//
//  Signaling via Firestore:  /calls/{callId}
//  ICE candidates:  /calls/{callId}/callerCandidates  (caller)
//                   /calls/{callId}/calleeCandidates  (callee)
//
//  Call flow:
//   Caller → creates offer → writes to Firestore
//   Callee → reads offer → creates answer → writes to Firestore
//   Both   → exchange ICE candidates via Firestore sub-collections
// =============================================================================
class WebRTCCallScreen extends StatefulWidget {
  final String conversationId;
  final String localUserId;
  final String remoteUserId;
  final String remoteName;
  final String remoteImage;
  final bool   isVideo;
  final bool   isCaller;

  const WebRTCCallScreen({
    Key? key,
    required this.conversationId,
    required this.localUserId,
    required this.remoteUserId,
    required this.remoteName,
    required this.remoteImage,
    required this.isVideo,
    required this.isCaller,
  }) : super(key: key);

  @override
  State<WebRTCCallScreen> createState() => _WebRTCCallScreenState();
}

class _WebRTCCallScreenState extends State<WebRTCCallScreen> {
  // ── WebRTC objects ─────────────────────────────────────────────────────
  RTCPeerConnection?      _peerConn;
  MediaStream?            _localStream;
  MediaStream?            _remoteStream;
  final RTCVideoRenderer  _localRenderer  = RTCVideoRenderer();
  final RTCVideoRenderer  _remoteRenderer = RTCVideoRenderer();

  // ── Firestore refs ─────────────────────────────────────────────────────
  late final String                _callId;
  late final DocumentReference     _callDoc;
  StreamSubscription?              _answerSub;
  StreamSubscription?              _candidateSub;
  StreamSubscription?              _callStatusSub;

  // ── State ─────────────────────────────────────────────────────────────
  bool _isConnected      = false;
  bool _isMuted          = false;
  bool _isCameraOff      = false;
  bool _isSpeakerOn      = true;
  bool _isFrontCamera    = true;
  CallStatus _callStatus = CallStatus.connecting;
  Duration   _callDuration = Duration.zero;
  Timer?     _durationTimer;

  // ICE server config — use your own TURN server in production
  static const Map<String, dynamic> _iceConfig = {
    'iceServers': [
      {'urls': 'stun:stun.l.google.com:19302'},
      {'urls': 'stun:stun1.l.google.com:19302'},
      // Add TURN server for NAT traversal in production:
      // {
      //   'urls': 'turn:your.turn.server:3478',
      //   'username': 'user',
      //   'credential': 'pass',
      // }
    ],
  };

  @override
  void initState() {
    super.initState();
    _callId  = '${widget.conversationId}_${DateTime.now().millisecondsSinceEpoch}';
    _callDoc = FirebaseFirestore.instance.collection('calls').doc(_callId);
    _initRenderers().then((_) {
      widget.isCaller ? _startCall() : _joinCall();
    });
  }

  @override
  void dispose() {
    _cleanUp();
    super.dispose();
  }

  // ── Init renderers ────────────────────────────────────────────────────
  Future<void> _initRenderers() async {
    await _localRenderer.initialize();
    await _remoteRenderer.initialize();
  }

  // ── Create peer connection ────────────────────────────────────────────
  Future<RTCPeerConnection> _createPeerConnection() async {
    final pc = await createPeerConnection(_iceConfig);

    // On remote track received
    pc.onTrack = (event) {
      if (event.streams.isNotEmpty) {
        setState(() {
          _remoteStream = event.streams[0];
          _remoteRenderer.srcObject = _remoteStream;
        });
      }
    };

    // On connection state change
    pc.onConnectionState = (state) {
      if (!mounted) return;
      setState(() {
        if (state == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
          _isConnected  = true;
          _callStatus   = CallStatus.connected;
          _startTimer();
        } else if (state ==
                RTCPeerConnectionState.RTCPeerConnectionStateDisconnected ||
            state == RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
          _callStatus = CallStatus.ended;
          _endCall();
        }
      });
    };

    return pc;
  }

  // ── Get local media ───────────────────────────────────────────────────
  Future<MediaStream> _getLocalStream() async {
    final constraints = <String, dynamic>{
      'audio': true,
      'video': widget.isVideo
          ? {
              'facingMode': _isFrontCamera ? 'user' : 'environment',
              'mandatory': {
                'minWidth'     : '640',
                'minHeight'    : '480',
                'minFrameRate' : '30',
              }
            }
          : false,
    };
    return await navigator.mediaDevices.getUserMedia(constraints);
  }

  // ── CALLER: start call ────────────────────────────────────────────────
  Future<void> _startCall() async {
    try {
      _localStream = await _getLocalStream();
      setState(() => _localRenderer.srcObject = _localStream);

      _peerConn = await _createPeerConnection();

      // Add local tracks
      _localStream!.getTracks().forEach((track) {
        _peerConn!.addTrack(track, _localStream!);
      });

      // Send ICE candidates to Firestore
      _peerConn!.onIceCandidate = (candidate) {
        if (candidate.candidate != null) {
          _callDoc.collection('callerCandidates').add(candidate.toMap());
        }
      };

      // Create SDP offer
      final offer = await _peerConn!.createOffer();
      await _peerConn!.setLocalDescription(offer);

      // Write call document
      await _callDoc.set({
        'callerId'     : widget.localUserId,
        'calleeId'     : widget.remoteUserId,
        'conversationId': widget.conversationId,
        'isVideo'      : widget.isVideo,
        'status'       : 'ringing',
        'offer'        : {'type': offer.type, 'sdp': offer.sdp},
        'createdAt'    : FieldValue.serverTimestamp(),
      });

      // Send notification to callee
      await FirebaseFirestore.instance.collection('notifications').add({
        'userId'    : widget.remoteUserId,
        'title'     : widget.isVideo ? 'Incoming video call' : 'Incoming voice call',
        'body'      : 'From ${widget.remoteName}',
        'type'      : widget.isVideo ? 'video_call' : 'voice_call',
        'callId'    : _callId,
        'isRead'    : false,
        'createdAt' : FieldValue.serverTimestamp(),
      });

      // Listen for answer
      _answerSub = _callDoc.snapshots().listen((snap) async {
        if (!snap.exists) return;
        final data   = snap.data() as Map<String, dynamic>? ?? {};
        final answer = data['answer'] as Map<String, dynamic>?;
        if (answer != null &&
            _peerConn!.signalingState !=
                RTCSignalingState.RTCSignalingStateStable) {
          await _peerConn!.setRemoteDescription(
            RTCSessionDescription(answer['sdp'], answer['type']),
          );
        }
        if (data['status'] == 'rejected' ||
            data['status'] == 'ended') {
          _endCall();
        }
      });

      // Listen for callee ICE candidates
      _candidateSub = _callDoc
          .collection('calleeCandidates')
          .snapshots()
          .listen((snap) {
        for (final change in snap.docChanges) {
          if (change.type == DocumentChangeType.added) {
            final c = change.doc.data() as Map<String, dynamic>;
            _peerConn!.addCandidate(RTCIceCandidate(
                c['candidate'], c['sdpMid'], c['sdpMLineIndex']));
          }
        }
      });

      setState(() => _callStatus = CallStatus.ringing);
    } catch (e) {
      debugPrint('WebRTC startCall error: $e');
      _endCall();
    }
  }

  // ── CALLEE: join call ─────────────────────────────────────────────────
  Future<void> _joinCall() async {
    try {
      _localStream = await _getLocalStream();
      setState(() => _localRenderer.srcObject = _localStream);

      _peerConn = await _createPeerConnection();

      _localStream!.getTracks().forEach((track) {
        _peerConn!.addTrack(track, _localStream!);
      });

      _peerConn!.onIceCandidate = (candidate) {
        if (candidate.candidate != null) {
          _callDoc.collection('calleeCandidates').add(candidate.toMap());
        }
      };

      final callSnap = await _callDoc.get();
      final callData = callSnap.data() as Map<String, dynamic>? ?? {};
      final offer    = callData['offer'] as Map<String, dynamic>?;
      if (offer == null) {
        _endCall();
        return;
      }

      await _peerConn!.setRemoteDescription(
        RTCSessionDescription(offer['sdp'], offer['type']));

      final answer = await _peerConn!.createAnswer();
      await _peerConn!.setLocalDescription(answer);

      await _callDoc.update({
        'answer': {'type': answer.type, 'sdp': answer.sdp},
        'status': 'connected',
      });

      // Listen for caller ICE candidates
      _candidateSub = _callDoc
          .collection('callerCandidates')
          .snapshots()
          .listen((snap) {
        for (final change in snap.docChanges) {
          if (change.type == DocumentChangeType.added) {
            final c = change.doc.data() as Map<String, dynamic>;
            _peerConn!.addCandidate(RTCIceCandidate(
                c['candidate'], c['sdpMid'], c['sdpMLineIndex']));
          }
        }
      });

      // Listen if caller ends call
      _callStatusSub = _callDoc.snapshots().listen((snap) {
        if (!snap.exists) return;
        final data = snap.data() as Map<String, dynamic>? ?? {};
        if (data['status'] == 'ended') _endCall();
      });

      setState(() => _callStatus = CallStatus.connected);
    } catch (e) {
      debugPrint('WebRTC joinCall error: $e');
      _endCall();
    }
  }

  // ── End call ──────────────────────────────────────────────────────────
  Future<void> _endCall() async {
    try {
      await _callDoc.update({'status': 'ended'});
    } catch (_) {}
    _cleanUp();
    if (mounted) Navigator.pop(context);
  }

  void _cleanUp() {
    _durationTimer?.cancel();
    _answerSub?.cancel();
    _candidateSub?.cancel();
    _callStatusSub?.cancel();
    _localStream?.getTracks().forEach((t) => t.stop());
    _localStream?.dispose();
    _remoteStream?.dispose();
    _peerConn?.close();
    _localRenderer.dispose();
    _remoteRenderer.dispose();
  }

  void _startTimer() {
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _callDuration += const Duration(seconds: 1));
    });
  }

  // ── Controls ──────────────────────────────────────────────────────────
  void _toggleMute() {
    final audioTrack = _localStream?.getAudioTracks();
    if (audioTrack != null && audioTrack.isNotEmpty) {
      setState(() => _isMuted = !_isMuted);
      audioTrack[0].enabled = !_isMuted;
    }
  }

  void _toggleCamera() {
    if (!widget.isVideo) return;
    final videoTrack = _localStream?.getVideoTracks();
    if (videoTrack != null && videoTrack.isNotEmpty) {
      setState(() => _isCameraOff = !_isCameraOff);
      videoTrack[0].enabled = !_isCameraOff;
    }
  }

  void _switchCamera() async {
    if (!widget.isVideo) return;
    final videoTrack = _localStream?.getVideoTracks();
    if (videoTrack != null && videoTrack.isNotEmpty) {
      await Helper.switchCamera(videoTrack[0]);
      setState(() => _isFrontCamera = !_isFrontCamera);
    }
  }

  void _toggleSpeaker() {
    setState(() => _isSpeakerOn = !_isSpeakerOn);
    // Platform-specific speaker toggle handled by flutter_webrtc
  }

  // ── Duration formatter ────────────────────────────────────────────────
  String _fmtDuration(Duration d) {
    final h  = d.inHours.toString().padLeft(2, '0');
    final m  = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s  = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return d.inHours > 0 ? '$h:$m:$s' : '$m:$s';
  }

  // ── BUILD ─────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: widget.isVideo ? _buildVideoCallUI() : _buildVoiceCallUI(),
    );
  }

  // ──────────────────────────────────────────────────────────────────────
  //  VIDEO CALL UI
  // ──────────────────────────────────────────────────────────────────────
  Widget _buildVideoCallUI() {
    return Stack(
      children: [
        // ── Full-screen remote video ──
        Positioned.fill(
          child: _isConnected
              ? RTCVideoView(_remoteRenderer, objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover)
              : _buildConnectingOverlay(),
        ),

        // ── Local video PiP (top-right) ──
        Positioned(
          top   : 60,
          right : 16,
          child : Container(
            width : 110,
            height: 160,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white, width: 2),
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withOpacity(0.4),
                    blurRadius: 10)
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: _isCameraOff
                  ? Container(
                      color: Colors.grey.shade900,
                      child: const Center(
                          child: Icon(Icons.videocam_off_rounded,
                              color: Colors.white, size: 32)))
                  : RTCVideoView(_localRenderer, mirror: _isFrontCamera),
            ),
          ),
        ),

        // ── Top gradient + info ──
        Positioned(
          top : 0,
          left: 0,
          right: 0,
          child: Container(
            padding: EdgeInsets.fromLTRB(
                16, MediaQuery.of(context).padding.top + 12, 16, 20),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin  : Alignment.topCenter,
                end    : Alignment.bottomCenter,
                colors : [Color(0xCC000000), Colors.transparent],
              ),
            ),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new_rounded,
                      color: Colors.white),
                  onPressed: _endCall,
                ),
                const Spacer(),
                Column(
                  children: [
                    Text(_callStatus.label,
                        style: const TextStyle(
                            color: Colors.white60, fontSize: 13)),
                    if (_callStatus == CallStatus.connected)
                      Text(_fmtDuration(_callDuration),
                          style: const TextStyle(
                              color: Colors.white, fontSize: 15,
                              fontWeight: FontWeight.bold)),
                  ],
                ),
                const Spacer(),
                IconButton(
                  icon: Icon(
                      _isFrontCamera
                          ? Icons.flip_camera_ios_rounded
                          : Icons.flip_camera_ios_outlined,
                      color: Colors.white),
                  onPressed: _switchCamera,
                ),
              ],
            ),
          ),
        ),

        // ── Bottom controls ──
        Positioned(
          bottom: 0,
          left  : 0,
          right : 0,
          child : _buildVideoControls(),
        ),
      ],
    );
  }

  Widget _buildVideoControls() {
    return Container(
      padding: EdgeInsets.fromLTRB(
          24, 20, 24, MediaQuery.of(context).padding.bottom + 24),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin  : Alignment.bottomCenter,
          end    : Alignment.topCenter,
          colors : [Color(0xCC000000), Colors.transparent],
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _CallControlBtn(
            icon   : _isMuted ? Icons.mic_off_rounded : Icons.mic_rounded,
            label  : _isMuted ? 'Unmute' : 'Mute',
            onTap  : _toggleMute,
            active : _isMuted,
          ),
          _CallControlBtn(
            icon   : _isCameraOff
                ? Icons.videocam_off_rounded
                : Icons.videocam_rounded,
            label  : _isCameraOff ? 'Cam On' : 'Cam Off',
            onTap  : _toggleCamera,
            active : _isCameraOff,
          ),
          // End call button
          GestureDetector(
            onTap: _endCall,
            child: Container(
              width : 68,
              height: 68,
              decoration: const BoxDecoration(
                color : Colors.red,
                shape : BoxShape.circle,
              ),
              child: const Icon(Icons.call_end_rounded,
                  color: Colors.white, size: 32),
            ),
          ),
          _CallControlBtn(
            icon : _isSpeakerOn
                ? Icons.volume_up_rounded
                : Icons.volume_off_rounded,
            label : _isSpeakerOn ? 'Speaker' : 'Earpiece',
            onTap : _toggleSpeaker,
            active: _isSpeakerOn,
          ),
          _CallControlBtn(
            icon : Icons.flip_camera_ios_rounded,
            label: 'Flip',
            onTap: _switchCamera,
          ),
        ],
      ),
    );
  }

  // ──────────────────────────────────────────────────────────────────────
  //  VOICE CALL UI
  // ──────────────────────────────────────────────────────────────────────
  Widget _buildVoiceCallUI() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin : Alignment.topLeft,
          end   : Alignment.bottomRight,
          colors: [_kPurpleDeep, _kPurple, const Color(0xFF9B59B6)],
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            // Back
            Align(
              alignment: Alignment.topLeft,
              child: IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded,
                    color: Colors.white),
                onPressed: _endCall,
              ),
            ),

            const Spacer(),

            // Avatar
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white30, width: 3),
              ),
              child: CircleAvatar(
                radius: 72,
                backgroundColor: Colors.white24,
                backgroundImage: widget.remoteImage.isNotEmpty
                    ? NetworkImage(widget.remoteImage)
                    : null,
                child: widget.remoteImage.isEmpty
                    ? Text(
                        widget.remoteName.isNotEmpty
                            ? widget.remoteName[0].toUpperCase()
                            : '?',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 52,
                            fontWeight: FontWeight.bold))
                    : null,
              ),
            ),

            const SizedBox(height: 24),

            Text(widget.remoteName,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.bold)),

            const SizedBox(height: 10),

            Text(
              _callStatus == CallStatus.connected
                  ? _fmtDuration(_callDuration)
                  : _callStatus.label,
              style: const TextStyle(
                  color: Colors.white70, fontSize: 16),
            ),

            // Animated rings when ringing
            if (_callStatus == CallStatus.ringing ||
                _callStatus == CallStatus.connecting) ...[
              const SizedBox(height: 20),
              _PulsingRing(),
            ],

            const Spacer(),

            // Controls
            _buildVoiceControls(),

            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildVoiceControls() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        children: [
          // Top row: mute + speaker
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _CallControlBtn(
                icon  : _isMuted ? Icons.mic_off_rounded : Icons.mic_rounded,
                label : _isMuted ? 'Unmute' : 'Mute',
                onTap : _toggleMute,
                active: _isMuted,
                light : true,
              ),
              _CallControlBtn(
                icon : _isSpeakerOn
                    ? Icons.volume_up_rounded
                    : Icons.volume_off_rounded,
                label: _isSpeakerOn ? 'Speaker' : 'Earpiece',
                onTap: _toggleSpeaker,
                light: true,
              ),
            ],
          ),

          const SizedBox(height: 32),

          // End call button — big red
          GestureDetector(
            onTap: _endCall,
            child: Container(
              width : 80,
              height: 80,
              decoration: BoxDecoration(
                color: Colors.red,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                      color: Colors.red.withOpacity(0.4),
                      blurRadius: 16,
                      spreadRadius: 4)
                ],
              ),
              child: const Icon(Icons.call_end_rounded,
                  color: Colors.white, size: 36),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConnectingOverlay() {
    return Container(
      color: Colors.black,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircleAvatar(
            radius: 60,
            backgroundImage: widget.remoteImage.isNotEmpty
                ? NetworkImage(widget.remoteImage)
                : null,
            backgroundColor: Colors.grey.shade800,
            child: widget.remoteImage.isEmpty
                ? Text(
                    widget.remoteName.isNotEmpty
                        ? widget.remoteName[0].toUpperCase()
                        : '?',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 40,
                        fontWeight: FontWeight.bold))
                : null,
          ),
          const SizedBox(height: 20),
          Text(widget.remoteName,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          Text(_callStatus.label,
              style: const TextStyle(color: Colors.white60, fontSize: 15)),
          const SizedBox(height: 24),
          const CircularProgressIndicator(color: Colors.white54, strokeWidth: 2),
        ],
      ),
    );
  }
}

// =============================================================================
//  CALL STATUS ENUM
// =============================================================================
enum CallStatus { connecting, ringing, connected, ended }

extension on CallStatus {
  String get label {
    switch (this) {
      case CallStatus.connecting : return 'Connecting...';
      case CallStatus.ringing    : return 'Ringing...';
      case CallStatus.connected  : return 'Connected';
      case CallStatus.ended      : return 'Call Ended';
    }
  }
}

// =============================================================================
//  CALL CONTROL BUTTON
// =============================================================================
class _CallControlBtn extends StatelessWidget {
  final IconData icon;
  final String   label;
  final VoidCallback onTap;
  final bool     active;
  final bool     light;

  const _CallControlBtn({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
    this.light  = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width : 54,
            height: 54,
            decoration: BoxDecoration(
              color: active
                  ? Colors.white
                  : (light
                      ? Colors.white.withOpacity(0.2)
                      : Colors.black54),
              shape: BoxShape.circle,
            ),
            child: Icon(icon,
                color: active ? _kPurple : Colors.white, size: 24),
          ),
          const SizedBox(height: 6),
          Text(label,
              style: const TextStyle(color: Colors.white70, fontSize: 11)),
        ],
      ),
    );
  }
}

// =============================================================================
//  PULSING RING ANIMATION (for ringing state)
// =============================================================================
class _PulsingRing extends StatefulWidget {
  @override
  State<_PulsingRing> createState() => _PulsingRingState();
}

class _PulsingRingState extends State<_PulsingRing>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double>   _scale;
  late Animation<double>   _opacity;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1200))
      ..repeat();
    _scale   = Tween(begin: 0.9, end: 1.5).animate(
        CurvedAnimation(parent: _ctrl, curve: Curves.easeOut));
    _opacity = Tween(begin: 0.6, end: 0.0).animate(
        CurvedAnimation(parent: _ctrl, curve: Curves.easeOut));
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
      builder: (_, __) => Transform.scale(
        scale: _scale.value,
        child: Container(
          width : 60,
          height: 60,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
                color: Colors.white.withOpacity(_opacity.value), width: 3),
          ),
        ),
      ),
    );
  }
}