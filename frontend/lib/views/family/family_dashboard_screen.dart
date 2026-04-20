import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';
import 'group_chat_screen.dart';
import 'emotion_trends_screen.dart';

class FamilyDashboardScreen extends StatefulWidget {
  const FamilyDashboardScreen({super.key});

  @override
  State<FamilyDashboardScreen> createState() => _FamilyDashboardScreenState();
}

class _FamilyDashboardScreenState extends State<FamilyDashboardScreen> {
  final _codeController = TextEditingController();
  bool _isLinking = false;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final isLinked = auth.user?.linkedElder != null;

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Stack(
        children: [
          // Background gradient orbs
          Positioned(
            top: -80,
            left: -80,
            child: Container(
              width: 300, height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [AppTheme.primary.withOpacity(0.08), Colors.transparent],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 100,
            right: -60,
            child: Container(
              width: 220, height: 220,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [AppTheme.primaryDark.withOpacity(0.06), Colors.transparent],
                ),
              ),
            ),
          ),

          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Header ────────────────────────────────────────────
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Family', style: GoogleFonts.poppins(
                              fontSize: 13, color: AppTheme.primary, fontWeight: FontWeight.w600,
                            )),
                            Text('Dashboard', style: GoogleFonts.poppins(
                              fontSize: 30, fontWeight: FontWeight.w800, color: AppTheme.textPrimary,
                            )),
                          ],
                        ),
                      ),
                      _GlassIconButton(
                        icon: Icons.logout_rounded,
                        onTap: () => auth.logout(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),

                  // ── Elder Status Card (if linked) ─────────────────────
                  if (isLinked) ...[
                    _ElderStatusCard(),
                    const SizedBox(height: 24),
                    Text('Quick Actions', style: GoogleFonts.poppins(
                      fontSize: 16, fontWeight: FontWeight.w600, color: AppTheme.textSecondary,
                    )),
                    const SizedBox(height: 14),
                    GridView.count(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisCount: 2,
                      crossAxisSpacing: 14,
                      mainAxisSpacing: 14,
                      childAspectRatio: 1.0,
                      children: [
                        _ActionTile(
                          title: 'Family Chat',
                          icon: Icons.forum_rounded,
                          color: AppTheme.primary,
                          onTap: () {
                            final elderId = auth.user?.linkedElder ?? '';
                            final elderName = 'Elder';
                            Navigator.push(context, MaterialPageRoute(
                              builder: (_) => GroupChatScreen(
                                roomId: elderId,
                                elderName: elderName,
                              ),
                            ));
                          },
                        ),
                        _ActionTile(
                          title: 'Emotion Trends',
                          icon: Icons.bar_chart_rounded,
                          color: AppTheme.warning,
                          onTap: () {
                            final elderId = auth.user?.linkedElder ?? '';
                            Navigator.push(context, MaterialPageRoute(
                              builder: (_) => EmotionTrendsScreen(
                                elderId: elderId,
                                elderName: 'Elder',
                              ),
                            ));
                          },
                        ),
                        _ActionTile(title: 'Health Status', icon: Icons.favorite_rounded, color: AppTheme.danger, onTap: () {}),
                        _ActionTile(title: 'Settings', icon: Icons.settings_rounded, color: AppTheme.textSecondary, onTap: () {}),
                      ],
                    ),
                  ],

                  // ── Link Account Section (if not linked) ──────────────
                  if (!isLinked) ...[
                    _LinkAccountCard(
                      codeController: _codeController,
                      isLinking: _isLinking,
                      onScanQr: () => _openQrScanner(context, auth),
                      onSubmit: () => _submitCode(context, auth),
                    ),
                  ],

                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _openQrScanner(BuildContext context, AuthProvider auth) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _QrScannerSheet(
        onCodeScanned: (code) async {
          Navigator.pop(context);
          await _link(context, auth, code);
        },
      ),
    );
  }

  Future<void> _submitCode(BuildContext context, AuthProvider auth) async {
    final code = _codeController.text.trim().toUpperCase();
    if (code.isEmpty) return;
    await _link(context, auth, code);
  }

  Future<void> _link(BuildContext context, AuthProvider auth, String code) async {
    setState(() => _isLinking = true);
    final success = await auth.linkAccounts(code);
    if (!mounted) return;
    setState(() => _isLinking = false);

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(
        success ? '🎉 Successfully linked to your Elder!' : '❌ Invalid or expired code. Try again.',
        style: GoogleFonts.poppins(),
      ),
      backgroundColor: success ? AppTheme.primaryDark : AppTheme.danger,
    ));
  }
}

// ─── Elder Status Card ────────────────────────────────────────────────────────

class _ElderStatusCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: AppTheme.cardDark.withOpacity(0.9),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppTheme.primary.withOpacity(0.2)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 52, height: 52,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [AppTheme.primary, AppTheme.primaryDark]),
                      shape: BoxShape.circle,
                      boxShadow: [BoxShadow(color: AppTheme.primaryGlow, blurRadius: 16)],
                    ),
                    child: const Icon(Icons.person_rounded, color: Colors.black, size: 30),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Elder Companion', style: GoogleFonts.poppins(
                          fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.textPrimary,
                        )),
                        Row(
                          children: [
                            Container(
                              width: 8, height: 8,
                              decoration: const BoxDecoration(color: AppTheme.primary, shape: BoxShape.circle),
                            ),
                            const SizedBox(width: 6),
                            Text('Account Linked', style: GoogleFonts.poppins(
                              fontSize: 13, color: AppTheme.primary,
                            )),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppTheme.primary.withOpacity(0.3)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('😊', style: TextStyle(fontSize: 16)),
                        const SizedBox(width: 4),
                        Text('Happy', style: GoogleFonts.poppins(
                          fontSize: 12, color: AppTheme.primary, fontWeight: FontWeight.w600,
                        )),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.chat_bubble_outline_rounded, color: AppTheme.primary, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text('"I had a lovely walk in the garden today"', style: GoogleFonts.poppins(
                        fontSize: 13, color: AppTheme.textSecondary, fontStyle: FontStyle.italic,
                      )),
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
}

// ─── Link Account Card ────────────────────────────────────────────────────────

class _LinkAccountCard extends StatelessWidget {
  final TextEditingController codeController;
  final bool isLinking;
  final VoidCallback onScanQr;
  final VoidCallback onSubmit;

  const _LinkAccountCard({
    required this.codeController, required this.isLinking,
    required this.onScanQr, required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppTheme.cardDark.withOpacity(0.9),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppTheme.primary.withOpacity(0.2)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.link_rounded, color: AppTheme.primary, size: 24),
                  ),
                  const SizedBox(width: 14),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Link Elder Account', style: GoogleFonts.poppins(
                        fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.textPrimary,
                      )),
                      Text('Connect to your family member', style: GoogleFonts.poppins(
                        fontSize: 13, color: AppTheme.textSecondary,
                      )),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // Scan QR Button
              GestureDetector(
                onTap: onScanQr,
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [AppTheme.primary, AppTheme.primaryDark]),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [BoxShadow(color: AppTheme.primaryGlow, blurRadius: 20)],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.qr_code_scanner_rounded, color: Colors.black, size: 28),
                      const SizedBox(width: 12),
                      Text('SCAN QR CODE', style: GoogleFonts.poppins(
                        color: Colors.black, fontSize: 16, fontWeight: FontWeight.w800,
                      )),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              Row(
                children: [
                  Expanded(child: Divider(color: AppTheme.primary.withOpacity(0.2))),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text('or enter manually', style: GoogleFonts.poppins(
                      fontSize: 12, color: AppTheme.textSecondary,
                    )),
                  ),
                  Expanded(child: Divider(color: AppTheme.primary.withOpacity(0.2))),
                ],
              ),
              const SizedBox(height: 16),

              TextField(
                controller: codeController,
                textCapitalization: TextCapitalization.characters,
                style: GoogleFonts.poppins(
                  color: AppTheme.primary, fontSize: 22,
                  fontWeight: FontWeight.bold, letterSpacing: 4,
                ),
                textAlign: TextAlign.center,
                decoration: InputDecoration(
                  hintText: 'ABCD1234',
                  hintStyle: GoogleFonts.poppins(
                    color: AppTheme.textSecondary.withOpacity(0.5),
                    fontSize: 20, letterSpacing: 2,
                  ),
                ),
              ),
              const SizedBox(height: 16),

              SizedBox(
                width: double.infinity,
                height: 56,
                child: OutlinedButton(
                  onPressed: isLinking ? null : onSubmit,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.primary,
                    side: const BorderSide(color: AppTheme.primary),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  child: isLinking
                      ? const SizedBox(width: 20, height: 20,
                          child: CircularProgressIndicator(color: AppTheme.primary, strokeWidth: 2))
                      : Text('CONNECT', style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 15)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── QR Scanner Sheet ──────────────────────────────────────────────────────────

class _QrScannerSheet extends StatefulWidget {
  final ValueChanged<String> onCodeScanned;
  const _QrScannerSheet({required this.onCodeScanned});

  @override
  State<_QrScannerSheet> createState() => _QrScannerSheetState();
}

class _QrScannerSheetState extends State<_QrScannerSheet> {
  bool _scanned = false;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      decoration: const BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 44, height: 4,
            decoration: BoxDecoration(color: AppTheme.primary.withOpacity(0.5), borderRadius: BorderRadius.circular(2)),
          ),
          const SizedBox(height: 20),
          Text('Scan Elder\'s QR Code', style: GoogleFonts.poppins(
            fontSize: 20, fontWeight: FontWeight.bold, color: AppTheme.textPrimary,
          )),
          const SizedBox(height: 6),
          Text('Point camera at the QR code shown on the Elder\'s phone', style: GoogleFonts.poppins(
            fontSize: 13, color: AppTheme.textSecondary,
          )),
          const SizedBox(height: 20),
          Expanded(
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              child: Stack(
                children: [
                  MobileScanner(
                    onDetect: (capture) {
                      if (_scanned) return;
                      final barcodes = capture.barcodes;
                      if (barcodes.isNotEmpty) {
                        final code = barcodes.first.rawValue;
                        if (code != null && code.isNotEmpty) {
                          _scanned = true;
                          widget.onCodeScanned(code);
                        }
                      }
                    },
                  ),
                  // Scan overlay
                  Center(
                    child: Container(
                      width: 220,
                      height: 220,
                      decoration: BoxDecoration(
                        border: Border.all(color: AppTheme.primary, width: 2),
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Action Tile ──────────────────────────────────────────────────────────────

class _ActionTile extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _ActionTile({required this.title, required this.icon, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: AppTheme.cardDark,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withOpacity(0.2)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 28),
            ),
            const SizedBox(height: 12),
            Text(title, textAlign: TextAlign.center, style: GoogleFonts.poppins(
              fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textPrimary,
            )),
          ],
        ),
      ),
    );
  }
}

class _GlassIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _GlassIconButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 46, height: 46,
        decoration: BoxDecoration(
          color: AppTheme.cardDark,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppTheme.primary.withOpacity(0.2)),
        ),
        child: Icon(icon, color: AppTheme.textPrimary, size: 22),
      ),
    );
  }
}
