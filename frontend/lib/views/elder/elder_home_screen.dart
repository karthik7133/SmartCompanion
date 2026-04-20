import 'dart:ui';
import 'dart:developer';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shimmer/shimmer.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/chat_provider.dart';
import '../family/group_chat_screen.dart';
import 'elder_chat_screen.dart';

class ElderHomeScreen extends StatefulWidget {
  const ElderHomeScreen({super.key});

  @override
  State<ElderHomeScreen> createState() => _ElderHomeScreenState();
}

class _ElderHomeScreenState extends State<ElderHomeScreen> with TickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnim;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(vsync: this, duration: const Duration(seconds: 2))
      ..repeat(reverse: true);
    _pulseAnim = Tween<double>(begin: 0.95, end: 1.05).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final user = Provider.of<AuthProvider>(context, listen: false).user;
      if (user != null) {
        Provider.of<ChatProvider>(context, listen: false).initSocket(user.id);
      }
    });
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning';
    if (hour < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Stack(
        children: [
          // Background gradient orb
          Positioned(
            top: -100,
            right: -100,
            child: Container(
              width: 320,
              height: 320,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [AppTheme.primary.withOpacity(0.12), Colors.transparent],
                ),
              ),
            ),
          ),

          SafeArea(
            child: Column(
              children: [
                // ── Header ──────────────────────────────────────────
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_greeting(), style: GoogleFonts.poppins(
                              fontSize: 14, color: AppTheme.primary, fontWeight: FontWeight.w600,
                            )),
                            Text(auth.user?.name ?? 'Friend', style: GoogleFonts.poppins(
                              fontSize: 28, fontWeight: FontWeight.w800, color: AppTheme.textPrimary,
                            )),
                          ],
                        ),
                      ),
                      // QR icon
                      _HeaderIcon(
                        icon: Icons.qr_code_2_rounded,
                        onTap: () => _showQrDialog(context, auth),
                        tooltip: 'Share Code',
                      ),
                      const SizedBox(width: 12),
                      _HeaderIcon(
                        icon: Icons.logout_rounded,
                        onTap: () {
                          // Reset companion-chat session before signing out
                          // so messages don't bleed into the next login.
                          Provider.of<ChatProvider>(context, listen: false)
                              .resetSession();
                          auth.logout();
                        },
                        tooltip: 'Logout',
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 32),

                // ── Status Widget ────────────────────────────────────
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: _GlassCard(
                    child: Row(
                      children: [
                        ScaleTransition(
                          scale: _pulseAnim,
                          child: Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              color: AppTheme.primary.withOpacity(0.15),
                              shape: BoxShape.circle,
                              boxShadow: [BoxShadow(color: AppTheme.primaryGlow, blurRadius: 16)],
                            ),
                            child: const Icon(Icons.favorite_rounded, color: AppTheme.primary, size: 28),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Your companion is here', style: GoogleFonts.poppins(
                              fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.textPrimary,
                            )),
                            Row(
                              children: [
                                Container(
                                  width: 8, height: 8,
                                  decoration: const BoxDecoration(color: AppTheme.primary, shape: BoxShape.circle),
                                ),
                                const SizedBox(width: 6),
                                Text('Active & listening', style: GoogleFonts.poppins(
                                  fontSize: 13, color: AppTheme.textSecondary,
                                )),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 32),

                // ── Action Cards ─────────────────────────────────────
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    children: [
                        _BigActionCard(
                          title: 'TALK TO MY COMPANION',
                          subtitle: 'Share your day, thoughts, and feelings',
                          icon: Icons.chat_bubble_rounded,
                          gradient: [const Color(0xFF65DB47), const Color(0xFF46A632)],
                          glowColor: AppTheme.primaryGlow,
                          onTap: () => _openChat(context),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: _SmallActionCard(
                                title: 'CALL\nFOR HELP',
                                icon: Icons.emergency_rounded,
                                color: AppTheme.danger,
                                glowColor: AppTheme.danger.withOpacity(0.3),
                                onTap: () => _callForHelp(context),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: _SmallActionCard(
                                title: 'FAMILY\nCHAT',
                                icon: Icons.group_rounded,
                                color: AppTheme.primary,
                                glowColor: AppTheme.primaryGlow,
                                onTap: () {
                                  final user = Provider.of<AuthProvider>(context, listen: false).user;
                                  if (user != null) {
                                    Navigator.push(context, MaterialPageRoute(
                                      builder: (_) => GroupChatScreen(roomId: user.id, elderName: user.name),
                                    ));
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: _SmallActionCard(
                                title: 'MY\nPHOTOS',
                                icon: Icons.photo_library_rounded,
                                color: AppTheme.warning,
                                glowColor: AppTheme.warning.withOpacity(0.3),
                                onTap: () => _viewPhotos(context),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(child: const SizedBox()),
                          ],
                        ),
                      ],
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _openChat(BuildContext context) {
    log('ElderHome: Navigating to full chat screen');
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ElderChatScreen()),
    );
  }

  void _callForHelp(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: _GlassCard(
          border: Border.all(color: AppTheme.danger.withOpacity(0.4)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.emergency_rounded, color: AppTheme.danger, size: 60),
              const SizedBox(height: 16),
              Text('Call for Help?', style: GoogleFonts.poppins(
                fontSize: 24, fontWeight: FontWeight.bold, color: AppTheme.textPrimary,
              )),
              const SizedBox(height: 8),
              Text('Your family will be alerted immediately.',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(fontSize: 14, color: AppTheme.textSecondary)),
              const SizedBox(height: 28),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.textSecondary,
                        side: const BorderSide(color: Color(0xFF2A382A)),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        final chat = Provider.of<ChatProvider>(context, listen: false);
                        chat.callForHelp();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('🚨 Help alert sent!', style: GoogleFonts.poppins()),
                            backgroundColor: AppTheme.danger,
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.danger,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: const Text('SEND ALERT'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _viewPhotos(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _PhotoMemories(),
    );
  }

  void _showQrDialog(BuildContext context, AuthProvider auth) async {
    // Show loading
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator(color: AppTheme.primary)),
    );

    final code = await auth.generateInviteCode();
    if (!mounted) return;
    Navigator.pop(context); // close loader

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: _GlassCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Share with Family', style: GoogleFonts.poppins(
                fontSize: 20, fontWeight: FontWeight.bold, color: AppTheme.textPrimary,
              )),
              const SizedBox(height: 6),
              Text('Let them scan this QR code', style: GoogleFonts.poppins(
                fontSize: 13, color: AppTheme.textSecondary,
              )),
              const SizedBox(height: 24),
              if (code != null) ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [BoxShadow(color: AppTheme.primaryGlow, blurRadius: 20)],
                  ),
                  child: QrImageView(
                    data: code,
                    size: 200,
                    backgroundColor: Colors.white,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.primary.withOpacity(0.3)),
                  ),
                  child: Text(code, style: GoogleFonts.poppins(
                    fontSize: 28, fontWeight: FontWeight.w800,
                    color: AppTheme.primary, letterSpacing: 4,
                  )),
                ),
                const SizedBox(height: 8),
                Text('Valid for 24 hours', style: GoogleFonts.poppins(
                  fontSize: 12, color: AppTheme.textSecondary,
                )),
              ] else
                const Text('Failed to generate code. Try again.', style: TextStyle(color: AppTheme.danger)),
              const SizedBox(height: 20),
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text('Done', style: GoogleFonts.poppins(color: AppTheme.primary, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Chat Overlay ─────────────────────────────────────────────────────────────

class _ElderChatOverlay extends StatefulWidget {
  const _ElderChatOverlay();
  @override
  State<_ElderChatOverlay> createState() => _ElderChatOverlayState();
}

class _ElderChatOverlayState extends State<_ElderChatOverlay> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  int _prevCount = 0;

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

    // Auto-scroll only when message count changes
    final currentCount = chat.messages.length;
    if (currentCount != _prevCount) {
      _prevCount = currentCount;
      _scrollToBottom();
    }

    return Container(
      height: MediaQuery.of(context).size.height * 0.88,
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        border: Border.all(color: AppTheme.primary.withOpacity(0.2)),
      ),
      child: Column(
        children: [
          // Handle bar
          const SizedBox(height: 12),
          Container(
            width: 44, height: 4,
            decoration: BoxDecoration(
              color: AppTheme.primary.withOpacity(0.4),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.psychology_rounded, color: AppTheme.primary, size: 22),
              const SizedBox(width: 8),
              Text('Companion Chat', style: GoogleFonts.poppins(
                fontSize: 20, fontWeight: FontWeight.bold, color: AppTheme.textPrimary,
              )),
            ],
          ),
          Divider(color: AppTheme.primary.withOpacity(0.15), height: 24),

          // Messages
          Expanded(
            child: chat.isLoadingHistory
                ? _HistoryShimmer()
                : chat.messages.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.chat_bubble_outline_rounded, size: 60, color: AppTheme.textSecondary.withOpacity(0.3)),
                            const SizedBox(height: 12),
                            Text('Say hello to your companion!', style: GoogleFonts.poppins(color: AppTheme.textSecondary)),
                          ],
                        ),
                      )
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                        itemCount: chat.messages.length,
                        itemBuilder: (_, index) {
                          final msg = chat.messages[index];
                          final isElder = msg.senderId != 'AI';
                          return _MessageBubble(msg: msg, isElder: isElder);
                        },
                      ),
          ),

          if (chat.isTyping)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  const Icon(Icons.psychology_rounded, color: AppTheme.primary, size: 16),
                  const SizedBox(width: 8),
                  Text('AI is thinking...', style: GoogleFonts.poppins(
                    color: AppTheme.primary, fontStyle: FontStyle.italic, fontSize: 13,
                  )),
                ],
              ),
            ),

          // Input
          Container(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom + 20,
              left: 16, right: 16, top: 12,
            ),
            decoration: BoxDecoration(
              color: AppTheme.cardDark,
              border: Border(top: BorderSide(color: AppTheme.primary.withOpacity(0.15))),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    style: GoogleFonts.poppins(color: AppTheme.textPrimary, fontSize: 17),
                    decoration: InputDecoration(
                      hintText: 'Type here...',
                      hintStyle: GoogleFonts.poppins(color: AppTheme.textSecondary),
                      filled: true,
                      fillColor: AppTheme.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(20),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                    ),
                    onSubmitted: (_) => _send(chat),
                  ),
                ),
                const SizedBox(width: 12),
                GestureDetector(
                  onTap: () => _send(chat),
                  child: Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppTheme.primary, AppTheme.primaryDark],
                      ),
                      shape: BoxShape.circle,
                      boxShadow: [BoxShadow(color: AppTheme.primaryGlow, blurRadius: 12)],
                    ),
                    child: const Icon(Icons.send_rounded, color: Colors.black, size: 22),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _send(ChatProvider chat) {
    final text = _controller.text.trim();
    if (text.isNotEmpty) {
      log('ChatOverlay: Sending message: $text');
      chat.sendChatMessage(text);
      _controller.clear();
    }
  }
}

class _MessageBubble extends StatelessWidget {
  final dynamic msg;
  final bool isElder;
  const _MessageBubble({required this.msg, required this.isElder});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: isElder ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        decoration: BoxDecoration(
          gradient: isElder
              ? const LinearGradient(colors: [AppTheme.primary, AppTheme.primaryDark])
              : null,
          color: isElder ? null : AppTheme.cardDark,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(20),
            topRight: const Radius.circular(20),
            bottomLeft: isElder ? const Radius.circular(20) : Radius.zero,
            bottomRight: isElder ? Radius.zero : const Radius.circular(20),
          ),
          boxShadow: isElder
              ? [BoxShadow(color: AppTheme.primaryGlow, blurRadius: 10)]
              : [],
        ),
        child: Column(
          crossAxisAlignment: isElder ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            if (!isElder)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.psychology_rounded, color: AppTheme.primary, size: 14),
                  const SizedBox(width: 4),
                  Text('Companion', style: GoogleFonts.poppins(
                    fontSize: 11, color: AppTheme.primary, fontWeight: FontWeight.w600,
                  )),
                ],
              ),
            if (!isElder) const SizedBox(height: 4),
            Text(msg.text, style: GoogleFonts.poppins(
              fontSize: 16,
              color: isElder ? Colors.black : AppTheme.textPrimary,
            )),
          ],
        ),
      ),
    );
  }
}

class _HistoryShimmer extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: AppTheme.cardDark,
      highlightColor: AppTheme.surface,
      child: ListView.builder(
        padding: const EdgeInsets.all(20),
        itemCount: 5,
        itemBuilder: (_, i) => Align(
          alignment: i.isEven ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 6),
            width: 200 + (i * 20.0),
            height: 46,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Photo Memories Sheet ──────────────────────────────────────────────────────

class _PhotoMemories extends StatelessWidget {
  final _labels = ['Family Dinner', 'Garden Walk', 'Birthday', 'Morning Tea', 'Grandkids', 'Sunset'];
  final _colors = [Colors.orange, Colors.green, Colors.pink, Colors.amber, Colors.purple, Colors.teal];
  final _icons = [
    Icons.restaurant_rounded, Icons.nature_rounded, Icons.cake_rounded,
    Icons.local_cafe_rounded, Icons.child_care_rounded, Icons.wb_twilight_rounded,
  ];

  _PhotoMemories();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        border: Border.all(color: AppTheme.primary.withOpacity(0.2)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 44, height: 4,
            decoration: BoxDecoration(
              color: AppTheme.primary.withOpacity(0.4),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 16),
          Text('My Happy Memories', style: GoogleFonts.poppins(
            fontSize: 22, fontWeight: FontWeight.bold, color: AppTheme.textPrimary,
          )),
          Divider(color: AppTheme.primary.withOpacity(0.15), height: 24),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(20),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2, crossAxisSpacing: 14, mainAxisSpacing: 14,
              ),
              itemCount: 6,
              itemBuilder: (_, i) => Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [_colors[i].withOpacity(0.15), _colors[i].withOpacity(0.05)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _colors[i].withOpacity(0.3)),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(_icons[i], size: 44, color: _colors[i]),
                    const SizedBox(height: 10),
                    Text(_labels[i], style: GoogleFonts.poppins(
                      fontSize: 14, fontWeight: FontWeight.w600, color: _colors[i],
                    )),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Shared Widgets ──────────────────────────────────────────────────────────

class _GlassCard extends StatelessWidget {
  final Widget child;
  final BoxBorder? border;
  const _GlassCard({required this.child, this.border});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: AppTheme.cardDark.withOpacity(0.8),
            borderRadius: BorderRadius.circular(24),
            border: border ?? Border.all(color: AppTheme.primary.withOpacity(0.15)),
          ),
          child: child,
        ),
      ),
    );
  }
}

class _HeaderIcon extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final String tooltip;
  const _HeaderIcon({required this.icon, required this.onTap, required this.tooltip});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: AppTheme.cardDark,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.primary.withOpacity(0.2)),
          ),
          child: Icon(icon, color: AppTheme.textPrimary, size: 22),
        ),
      ),
    );
  }
}

class _BigActionCard extends StatelessWidget {
  final String title, subtitle;
  final IconData icon;
  final List<Color> gradient;
  final Color glowColor;
  final VoidCallback onTap;

  const _BigActionCard({
    required this.title, required this.subtitle, required this.icon,
    required this.gradient, required this.glowColor, required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: gradient, begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [BoxShadow(color: glowColor, blurRadius: 24, spreadRadius: 2)],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.2),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(icon, size: 36, color: Colors.black),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: GoogleFonts.poppins(
                    color: Colors.black, fontSize: 18, fontWeight: FontWeight.w800,
                  )),
                  Text(subtitle, style: GoogleFonts.poppins(
                    color: Colors.black54, fontSize: 13,
                  )),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios_rounded, color: Colors.black54, size: 18),
          ],
        ),
      ),
    );
  }
}

class _SmallActionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final Color glowColor;
  final VoidCallback onTap;

  const _SmallActionCard({
    required this.title, required this.icon,
    required this.color, required this.glowColor, required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: color.withOpacity(0.12),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: color.withOpacity(0.3)),
          boxShadow: [BoxShadow(color: glowColor, blurRadius: 16)],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 44, color: color),
            const SizedBox(height: 12),
            Text(title, textAlign: TextAlign.center, style: GoogleFonts.poppins(
              fontSize: 14, fontWeight: FontWeight.w700, color: color,
            )),
          ],
        ),
      ),
    );
  }
}
