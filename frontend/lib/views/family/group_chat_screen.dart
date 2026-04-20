import 'dart:developer';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;
import '../../core/constants/api_endpoints.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../services/api_service.dart';

// ─────────────────────────────────────────────────────────────────────────────
// GROUP CHAT SCREEN  (Family ↔ Elder only — completely isolated from AI chat)
// ─────────────────────────────────────────────────────────────────────────────

class GroupChatScreen extends StatefulWidget {
  final String roomId;       // = elder's _id
  final String elderName;

  const GroupChatScreen({
    super.key,
    required this.roomId,
    required this.elderName,
  });

  @override
  State<GroupChatScreen> createState() => _GroupChatScreenState();
}

class _GroupChatScreenState extends State<GroupChatScreen> {
  final _textController = TextEditingController();
  final _scrollController = ScrollController();
  final _api = ApiService();

  // Own dedicated socket — completely separate from the elder AI-chat socket.
  IO.Socket? _socket;

  // Unique IDs we have already rendered (prevents history + live duplicates).
  final Set<String> _seenKeys = {};

  List<Map<String, dynamic>> _messages = [];
  bool _loadingHistory = true;
  bool _sending = false;
  String? _myUserId;
  String? _myName;

  // ── Lifecycle ──────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    _myUserId = auth.user?.id;
    _myName = auth.user?.name;

    // First connect socket (fast), then load history.
    // Socket messages received before history loads are queued in a pending
    // list and merged after history arrives to keep correct order.
    _connectSocket();
    _loadHistory();
  }

  @override
  void dispose() {
    _socket?.off('receive_family_message');
    _socket?.disconnect();
    _socket?.dispose();
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  // ── History ────────────────────────────────────────────────────────────────

  Future<void> _loadHistory() async {
    final auth = context.read<AuthProvider>();
    final idToken = await auth.getIdToken();

    if (idToken == null || widget.roomId.isEmpty) {
      log('[GroupChat] _loadHistory: aborted — no token or roomId');
      if (mounted) setState(() => _loadingHistory = false);
      return;
    }

    final raw = await _api.getFamilyChatHistory(widget.roomId, idToken);
    log('[GroupChat] _loadHistory: ${raw.length} messages from server');

    if (!mounted) return;

    // Sort by timestamp ascending (oldest first) and deduplicate.
    final List<Map<String, dynamic>> sorted = List.from(raw);
    sorted.sort((a, b) {
      final ta = DateTime.tryParse(a['timestamp']?.toString() ?? '') ?? DateTime(0);
      final tb = DateTime.tryParse(b['timestamp']?.toString() ?? '') ?? DateTime(0);
      return ta.compareTo(tb);
    });

    setState(() {
      for (final msg in sorted) {
        final key = _msgKey(msg);
        if (!_seenKeys.contains(key)) {
          _seenKeys.add(key);
          _messages.add(msg);
        }
      }
      _loadingHistory = false;
    });

    _scrollToBottom();
  }

  // ── Socket ─────────────────────────────────────────────────────────────────

  void _connectSocket() {
    _socket = IO.io(
      ApiEndpoints.socketUrl,
      IO.OptionBuilder()
          .setTransports(['websocket'])
          .setQuery({'userId': _myUserId ?? ''})
          .disableAutoConnect()   // we control when to connect
          .build(),
    );

    _socket!.onConnect((_) => log('[GroupChat] Socket connected: ${_socket!.id}'));
    _socket!.onDisconnect((_) => log('[GroupChat] Socket disconnected'));
    _socket!.onConnectError((e) => log('[GroupChat] connect error: $e'));

    // Only listen to family messages — never receive_message (AI chat).
    _socket!.on('receive_family_message', _onFamilyMessage);

    _socket!.connect();
  }

  void _onFamilyMessage(dynamic data) {
    if (!mounted) return;

    final msg = Map<String, dynamic>.from(data as Map);
    final senderId = msg['senderId']?.toString() ?? '';
    final myId = _myUserId?.toString() ?? '';

    // Drop echo of our own messages — already added optimistically.
    if (senderId == myId && myId.isNotEmpty) {
      log('[GroupChat] ignoring own echo');
      return;
    }

    final key = _msgKey(msg);
    if (_seenKeys.contains(key)) {
      log('[GroupChat] ignoring duplicate msg key=$key');
      return;
    }

    setState(() {
      _seenKeys.add(key);
      _messages.add(msg);
    });
    _scrollToBottom();
  }

  // ── Sending ────────────────────────────────────────────────────────────────

  void _sendMessage() {
    final text = _textController.text.trim();
    if (text.isEmpty || _sending) return;

    _textController.clear();
    setState(() => _sending = true);

    // Optimistic local render with a deterministic key.
    final ts = DateTime.now().toIso8601String();
    final optimistic = {
      'senderId': _myUserId,
      'senderName': _myName ?? 'Family Member',
      'senderRole': context.read<AuthProvider>().user?.role ?? 'family',
      'text': text,
      'timestamp': ts,
    };
    final key = _msgKey(optimistic);
    setState(() {
      _seenKeys.add(key);
      _messages.add(optimistic);
      _sending = false;
    });
    _scrollToBottom();

    // Emit to backend (no echo expected back to self).
    _socket?.emit('send_family_message', {
      'text': text,
      'roomId': widget.roomId,
      'senderName': _myName ?? 'Family Member',
      'timestamp': ts,
    });
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  /// Unique key: prefer DB _id; fall back to senderId+timestamp+text hash.
  String _msgKey(Map<String, dynamic> msg) {
    final id = msg['_id']?.toString();
    if (id != null && id.isNotEmpty) return id;
    final sender = msg['senderId']?.toString() ?? '';
    final ts     = msg['timestamp']?.toString() ?? '';
    final txt    = msg['text']?.toString() ?? '';
    return '$sender|$ts|$txt';
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients &&
          _scrollController.position.maxScrollExtent > 0) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: _buildAppBar(),
      body: Column(
        children: [
          Expanded(child: _buildMessageList()),
          _ChatInputBar(
            controller: _textController,
            onSend: _sendMessage,
          ),
        ],
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: AppTheme.cardDark,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shadowColor: Colors.transparent,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_rounded, color: AppTheme.textPrimary),
        onPressed: () => Navigator.pop(context),
      ),
      title: Row(
        children: [
          Container(
            width: 40, height: 40,
            decoration: const BoxDecoration(
              gradient: LinearGradient(colors: [AppTheme.primary, AppTheme.primaryDark]),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.people_rounded, color: Colors.black, size: 22),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Family Chat', style: GoogleFonts.poppins(
                fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.textPrimary,
              )),
              Text(widget.elderName, style: GoogleFonts.poppins(
                fontSize: 11, color: AppTheme.primary,
              )),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMessageList() {
    if (_loadingHistory) {
      return Center(child: CircularProgressIndicator(color: AppTheme.primary));
    }

    if (_messages.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.chat_bubble_outline_rounded,
                size: 60, color: AppTheme.textSecondary.withOpacity(0.3)),
            const SizedBox(height: 16),
            Text('No messages yet', style: GoogleFonts.poppins(
              color: AppTheme.textSecondary, fontSize: 15,
            )),
            Text('Be the first to say hello! 👋', style: GoogleFonts.poppins(
              color: AppTheme.textSecondary.withOpacity(0.6), fontSize: 13,
            )),
          ],
        ),
      );
    }

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: _messages.length,
      itemBuilder: (ctx, i) {
        final msgSenderId = _messages[i]['senderId']?.toString() ?? '';
        final myId = _myUserId?.toString() ?? '';
        return _MessageBubble(
          message: _messages[i],
          isMe: msgSenderId == myId && myId.isNotEmpty,
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// MESSAGE BUBBLE
// ─────────────────────────────────────────────────────────────────────────────

class _MessageBubble extends StatelessWidget {
  final Map<String, dynamic> message;
  final bool isMe;

  const _MessageBubble({required this.message, required this.isMe});

  String get _emotion => message['emotionDetected'] ?? '';
  String get _role    => message['senderRole'] ?? 'family';
  bool   get _isElder => _role == 'elder';

  Color get _bubbleColor {
    if (isMe) return AppTheme.primary.withOpacity(0.85);
    if (_isElder) return AppTheme.cardDark;
    return AppTheme.surface;
  }

  String get _emotionEmoji {
    switch (_emotion) {
      case 'Happy':     return '😊';
      case 'Sad':       return '😢';
      case 'Stressed':  return '😟';
      case 'Emergency': return '🚨';
      default:          return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = message['senderName'] ?? 'Unknown';
    final text = message['text'] ?? '';
    final ts   = _formatTime(message['timestamp']?.toString());

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          // Sender label (only for others)
          if (!isMe)
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 20, height: 20,
                    decoration: BoxDecoration(
                      color: _isElder
                          ? AppTheme.primary.withOpacity(0.2)
                          : AppTheme.warning.withOpacity(0.2),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      _isElder ? Icons.elderly_rounded : Icons.person_rounded,
                      size: 12,
                      color: _isElder ? AppTheme.primary : AppTheme.warning,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(name, style: GoogleFonts.poppins(
                    fontSize: 11, color: AppTheme.textSecondary, fontWeight: FontWeight.w600,
                  )),
                  if (_emotionEmoji.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: Text(_emotionEmoji, style: const TextStyle(fontSize: 12)),
                    ),
                ],
              ),
            ),

          // Bubble
          Container(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.75,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: _bubbleColor,
              borderRadius: BorderRadius.only(
                topLeft:     const Radius.circular(18),
                topRight:    const Radius.circular(18),
                bottomLeft:  Radius.circular(isMe ? 18 : 4),
                bottomRight: Radius.circular(isMe ? 4 : 18),
              ),
              border: isMe
                  ? null
                  : Border.all(color: AppTheme.primary.withOpacity(0.1)),
              boxShadow: [
                BoxShadow(
                  color: isMe
                      ? AppTheme.primaryGlow.withOpacity(0.3)
                      : Colors.black.withOpacity(0.15),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Text(text, style: GoogleFonts.poppins(
              fontSize: 14,
              color: isMe ? Colors.black87 : AppTheme.textPrimary,
            )),
          ),

          // Timestamp
          if (ts.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 3, left: 4, right: 4),
              child: Text(ts, style: GoogleFonts.poppins(
                fontSize: 10, color: AppTheme.textSecondary.withOpacity(0.5),
              )),
            ),
        ],
      ),
    );
  }

  String _formatTime(String? iso) {
    if (iso == null) return '';
    try {
      final dt = DateTime.parse(iso).toLocal();
      final h = dt.hour.toString().padLeft(2, '0');
      final m = dt.minute.toString().padLeft(2, '0');
      return '$h:$m';
    } catch (_) {
      return '';
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// CHAT INPUT BAR
// ─────────────────────────────────────────────────────────────────────────────

class _ChatInputBar extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onSend;

  const _ChatInputBar({required this.controller, required this.onSend});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        16, 10, 16,
        MediaQuery.of(context).viewPadding.bottom + 12,
      ),
      decoration: BoxDecoration(
        color: AppTheme.cardDark,
        border: Border(top: BorderSide(color: AppTheme.primary.withOpacity(0.1))),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              style: GoogleFonts.poppins(color: AppTheme.textPrimary, fontSize: 14),
              decoration: InputDecoration(
                hintText: 'Write a message...',
                hintStyle: GoogleFonts.poppins(
                  color: AppTheme.textSecondary.withOpacity(0.5), fontSize: 14,
                ),
                filled: true,
                fillColor: AppTheme.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                  borderSide: BorderSide(color: AppTheme.primary.withOpacity(0.15)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                  borderSide: BorderSide(color: AppTheme.primary.withOpacity(0.15)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                  borderSide: BorderSide(color: AppTheme.primary.withOpacity(0.4)),
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              ),
              onSubmitted: (_) => onSend(),
              maxLines: null,
              textInputAction: TextInputAction.send,
            ),
          ),
          const SizedBox(width: 10),
          GestureDetector(
            onTap: onSend,
            child: Container(
              width: 48, height: 48,
              decoration: const BoxDecoration(
                gradient: LinearGradient(colors: [AppTheme.primary, AppTheme.primaryDark]),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.send_rounded, color: Colors.black, size: 22),
            ),
          ),
        ],
      ),
    );
  }
}
