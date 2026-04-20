import 'dart:developer';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shimmer/shimmer.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/chat_provider.dart';

// ─────────────────────────────────────────────────────────────────────────────
// ELDER CHAT SCREEN  (AI Companion chat — isolated from Family chat)
// ─────────────────────────────────────────────────────────────────────────────

class ElderChatScreen extends StatefulWidget {
  const ElderChatScreen({super.key});

  @override
  State<ElderChatScreen> createState() => _ElderChatScreenState();
}

class _ElderChatScreenState extends State<ElderChatScreen> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  int _prevMessageCount = 0;

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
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

  @override
  Widget build(BuildContext context) {
    final chat = Provider.of<ChatProvider>(context);

    // Auto-scroll only when new messages arrive (not on every rebuild).
    final currentCount = chat.messages.length;
    if (currentCount != _prevMessageCount) {
      _prevMessageCount = currentCount;
      _scrollToBottom();
    }

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: _buildAppBar(chat),
      body: Column(
        children: [
          // ── Messages ──────────────────────────────────────────────────────
          Expanded(child: _buildMessageList(chat)),

          // ── Typing indicator ─────────────────────────────────────────────
          if (chat.isTyping)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.psychology_rounded, color: AppTheme.primary, size: 16),
                  const SizedBox(width: 8),
                  Text('Potti is thinking…', style: GoogleFonts.poppins(
                    color: AppTheme.primary,
                    fontStyle: FontStyle.italic,
                    fontSize: 13,
                  )),
                  const SizedBox(width: 8),
                  _TypingDots(),
                ],
              ),
            ),

          // ── Input ─────────────────────────────────────────────────────────
          _buildInput(chat),

          SizedBox(height: MediaQuery.of(context).viewPadding.bottom),
        ],
      ),
    );
  }

  // ─── App Bar ───────────────────────────────────────────────────────────────

  PreferredSizeWidget _buildAppBar(ChatProvider chat) {
    return PreferredSize(
      preferredSize: const Size.fromHeight(80),
      child: Container(
        decoration: BoxDecoration(
          color: AppTheme.cardDark.withOpacity(0.95),
          boxShadow: [
            BoxShadow(
              color: AppTheme.primaryGlow.withOpacity(0.08),
              blurRadius: 20,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new_rounded,
                      color: AppTheme.primary, size: 22),
                  onPressed: () => Navigator.pop(context),
                ),
                const SizedBox(width: 6),
                Container(
                  width: 46, height: 46,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                        colors: [AppTheme.primary, AppTheme.primaryDark]),
                    boxShadow: [BoxShadow(color: AppTheme.primaryGlow, blurRadius: 10)],
                  ),
                  child: const Icon(Icons.psychology_rounded, color: Colors.black, size: 26),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('Potti Companion', style: GoogleFonts.poppins(
                        fontSize: 18, fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary,
                      )),
                      Row(
                        children: [
                          Container(
                            width: 7, height: 7,
                            decoration: const BoxDecoration(
                                color: AppTheme.primary, shape: BoxShape.circle),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            chat.isTyping ? 'Typing…' : 'Online & Listening',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: chat.isTyping
                                  ? AppTheme.primary
                                  : AppTheme.textSecondary,
                              fontStyle: chat.isTyping
                                  ? FontStyle.italic
                                  : FontStyle.normal,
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
      ),
    );
  }

  // ─── Message list ──────────────────────────────────────────────────────────

  Widget _buildMessageList(ChatProvider chat) {
    if (chat.isLoadingHistory) return _HistoryShimmer();

    if (chat.messages.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppTheme.primary.withOpacity(0.05),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.waving_hand_rounded,
                  size: 60, color: AppTheme.primary.withOpacity(0.5)),
            ),
            const SizedBox(height: 24),
            Text('Say hello to Potti!', style: GoogleFonts.poppins(
              fontSize: 18, color: AppTheme.textSecondary,
              fontWeight: FontWeight.w600,
            )),
            const SizedBox(height: 8),
            Text('Your AI companion is ready to chat.', style: GoogleFonts.poppins(
              fontSize: 14,
              color: AppTheme.textSecondary.withOpacity(0.7),
            )),
          ],
        ),
      );
    }

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      itemCount: chat.messages.length,
      itemBuilder: (_, index) {
        final msg     = chat.messages[index];
        final isElder = msg.senderId != 'AI';
        return _MessageBubble(msg: msg, isElder: isElder);
      },
    );
  }

  // ─── Input bar ─────────────────────────────────────────────────────────────

  Widget _buildInput(ChatProvider chat) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      decoration: BoxDecoration(
        color: AppTheme.cardDark,
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: AppTheme.primary.withOpacity(0.2)),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.2),
              blurRadius: 20,
              offset: const Offset(0, 5))
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _controller,
              style: GoogleFonts.poppins(
                  color: AppTheme.textPrimary, fontSize: 16),
              decoration: InputDecoration(
                hintText: 'Type your message…',
                hintStyle: GoogleFonts.poppins(
                    color: AppTheme.textSecondary),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                    horizontal: 24, vertical: 18),
              ),
              onSubmitted: (_) => _send(chat),
              textInputAction: TextInputAction.send,
              maxLines: null,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: GestureDetector(
              onTap: () => _send(chat),
              child: Container(
                width: 48, height: 48,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                      colors: [AppTheme.primary, AppTheme.primaryDark]),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(color: AppTheme.primaryGlow, blurRadius: 12)
                  ],
                ),
                child:
                    const Icon(Icons.send_rounded, color: Colors.black, size: 22),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _send(ChatProvider chat) {
    final text = _controller.text.trim();
    if (text.isNotEmpty) {
      log('ElderChatScreen: Sending message: $text');
      _controller.clear();
      chat.sendChatMessage(text);
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// MESSAGE BUBBLE
// ─────────────────────────────────────────────────────────────────────────────

class _MessageBubble extends StatelessWidget {
  final dynamic msg;
  final bool isElder;
  const _MessageBubble({required this.msg, required this.isElder});

  String _formatTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14.0),
      child: Column(
        crossAxisAlignment:
            isElder ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Align(
            alignment:
                isElder ? Alignment.centerRight : Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                  maxWidth: MediaQuery.of(context).size.width * 0.78),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (!isElder) ...[
                    Container(
                      width: 30, height: 30,
                      margin: const EdgeInsets.only(right: 8),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                            colors: [AppTheme.primary, AppTheme.primaryDark]),
                        boxShadow: [
                          BoxShadow(
                              color: AppTheme.primaryGlow.withOpacity(0.5),
                              blurRadius: 6)
                        ],
                      ),
                      child: const Icon(Icons.psychology_rounded,
                          size: 16, color: Colors.black),
                    ),
                  ],
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 18, vertical: 12),
                      decoration: BoxDecoration(
                        gradient: isElder
                            ? const LinearGradient(
                                colors: [AppTheme.primary, AppTheme.primaryDark],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              )
                            : const LinearGradient(
                                colors: [Color(0xFF2A2A2A), Color(0xFF1E1E1E)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                        borderRadius: BorderRadius.only(
                          topLeft:     const Radius.circular(22),
                          topRight:    const Radius.circular(22),
                          bottomLeft:  isElder ? const Radius.circular(22) : Radius.zero,
                          bottomRight: isElder ? Radius.zero : const Radius.circular(22),
                        ),
                        border: isElder
                            ? null
                            : Border.all(
                                color: AppTheme.primary.withOpacity(0.15)),
                        boxShadow: isElder
                            ? [
                                BoxShadow(
                                    color: AppTheme.primaryGlow.withOpacity(0.35),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4))
                              ]
                            : [
                                BoxShadow(
                                    color: Colors.black.withOpacity(0.2),
                                    blurRadius: 8,
                                    offset: const Offset(0, 4))
                              ],
                      ),
                      child: Text(
                        msg.text,
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          height: 1.4,
                          color: isElder ? Colors.black87 : AppTheme.textPrimary,
                          fontWeight: isElder ? FontWeight.w500 : FontWeight.w400,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Timestamp
          Padding(
            padding: EdgeInsets.only(
              top: 3,
              left: isElder ? 0 : 42,
              right: isElder ? 4 : 0,
            ),
            child: Text(
              _formatTime(msg.timestamp),
              style: GoogleFonts.poppins(
                fontSize: 10,
                color: AppTheme.textSecondary.withOpacity(0.45),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// TYPING DOTS ANIMATION
// ─────────────────────────────────────────────────────────────────────────────

class _TypingDots extends StatefulWidget {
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
            final opacity =
                (((_ctrl.value * 3 - i) % 3 + 3) % 3 < 1) ? 1.0 : 0.3;
            return AnimatedOpacity(
              opacity: opacity,
              duration: const Duration(milliseconds: 150),
              child: Container(
                width: 5, height: 5,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                decoration: const BoxDecoration(
                    color: AppTheme.primary, shape: BoxShape.circle),
              ),
            );
          }),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// HISTORY SHIMMER
// ─────────────────────────────────────────────────────────────────────────────

class _HistoryShimmer extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: AppTheme.cardDark,
      highlightColor: AppTheme.surface,
      child: ListView.builder(
        padding: const EdgeInsets.all(20),
        itemCount: 6,
        itemBuilder: (_, i) => Align(
          alignment: i.isEven ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 8),
            width: 180 + (i * 25.0 % 100),
            height: 52,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.only(
                topLeft:     const Radius.circular(22),
                topRight:    const Radius.circular(22),
                bottomLeft:  i.isEven ? const Radius.circular(22) : Radius.zero,
                bottomRight: i.isEven ? Radius.zero : const Radius.circular(22),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
