import 'dart:math';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pinput/pinput.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../core/theme/app_theme.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with TickerProviderStateMixin {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _otpController = TextEditingController();
  String _selectedRole = 'elder';
  late AnimationController _orbController;
  late Animation<double> _orbAnim;

  @override
  void initState() {
    super.initState();
    _orbController = AnimationController(vsync: this, duration: const Duration(seconds: 6))
      ..repeat(reverse: true);
    _orbAnim = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _orbController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _orbController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final isOtpStep = auth.step == AuthStep.otpSent || auth.step == AuthStep.verifying;

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Stack(
        children: [
          // Animated floating orbs
          _FloatingOrbs(animation: _orbAnim),

          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 24),
                  // Logo / Brand
                  Row(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [AppTheme.primary, AppTheme.primaryDark],
                          ),
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(color: AppTheme.primaryGlow, blurRadius: 20, spreadRadius: 2),
                          ],
                        ),
                        child: const Icon(Icons.favorite_rounded, color: Colors.black, size: 30),
                      ),
                      const SizedBox(width: 16),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('ElderCare', style: GoogleFonts.poppins(
                            fontSize: 22, fontWeight: FontWeight.w800, color: AppTheme.primary,
                          )),
                          Text('Companion AI', style: GoogleFonts.poppins(
                            fontSize: 12, color: AppTheme.textSecondary,
                          )),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 60),

                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 400),
                    transitionBuilder: (child, animation) => SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0.3, 0),
                        end: Offset.zero,
                      ).animate(animation),
                      child: FadeTransition(opacity: animation, child: child),
                    ),
                    child: isOtpStep
                        ? _OtpStep(key: const ValueKey('otp'), otpController: _otpController)
                        : _PhoneStep(
                            key: const ValueKey('phone'),
                            nameController: _nameController,
                            phoneController: _phoneController,
                            selectedRole: _selectedRole,
                            onRoleChanged: (r) => setState(() => _selectedRole = r),
                          ),
                  ),

                  if (auth.error != null) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppTheme.danger.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.danger.withOpacity(0.3)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.error_outline_rounded, color: AppTheme.danger, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(auth.error!, style: GoogleFonts.poppins(
                              color: AppTheme.danger, fontSize: 13,
                            )),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 36),

                  // CTA Button
                  _GlowButton(
                    label: isOtpStep ? 'VERIFY OTP' : 'SEND OTP',
                    isLoading: auth.isLoading,
                    onPressed: () async {
                      if (isOtpStep) {
                        final code = _otpController.text.trim();
                        if (code.length != 6) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Please enter the 6-digit OTP')),
                          );
                          return;
                        }
                        await auth.verifyOtp(code);
                      } else {
                        final name = _nameController.text.trim();
                        final phone = _phoneController.text.trim();
                        if (name.isEmpty || phone.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Please enter your name and phone number')),
                          );
                          return;
                        }
                        await auth.sendOtp(
                          phone: phone.startsWith('+') ? phone : '+91$phone',
                          name: name,
                          role: _selectedRole,
                        );
                      }
                    },
                  ),

                  if (isOtpStep) ...[
                    const SizedBox(height: 20),
                    Center(
                      child: TextButton(
                        onPressed: () => auth.resetToIdle(),
                        child: Text('← Change Number', style: GoogleFonts.poppins(
                          color: AppTheme.textSecondary, fontSize: 14,
                        )),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Phone Input Step ────────────────────────────────────────────────────────

class _PhoneStep extends StatelessWidget {
  final TextEditingController nameController;
  final TextEditingController phoneController;
  final String selectedRole;
  final ValueChanged<String> onRoleChanged;

  const _PhoneStep({
    super.key,
    required this.nameController,
    required this.phoneController,
    required this.selectedRole,
    required this.onRoleChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Welcome Back', style: GoogleFonts.poppins(
          fontSize: 34, fontWeight: FontWeight.w800, color: AppTheme.textPrimary,
        )),
        const SizedBox(height: 8),
        Text('Sign in to connect with your companion', style: GoogleFonts.poppins(
          fontSize: 15, color: AppTheme.textSecondary,
        )),
        const SizedBox(height: 40),
        _GlassInput(controller: nameController, hint: 'Your name', icon: Icons.person_outline_rounded),
        const SizedBox(height: 16),
        _GlassInput(
          controller: phoneController,
          hint: '+91 Phone Number',
          icon: Icons.phone_outlined,
          keyboardType: TextInputType.phone,
          prefix: const Text('+91 ', style: TextStyle(color: AppTheme.primary, fontWeight: FontWeight.bold)),
        ),
        const SizedBox(height: 28),
        Text('I am joining as:', style: GoogleFonts.poppins(
          fontSize: 14, color: AppTheme.textSecondary,
        )),
        const SizedBox(height: 12),
        Row(
          children: [
            _RoleChip(
              label: '🧓 Elder',
              selected: selectedRole == 'elder',
              onTap: () => onRoleChanged('elder'),
            ),
            const SizedBox(width: 12),
            _RoleChip(
              label: '👨‍👩‍👧 Family',
              selected: selectedRole == 'family',
              onTap: () => onRoleChanged('family'),
            ),
          ],
        ),
      ],
    );
  }
}

// ─── OTP Input Step ──────────────────────────────────────────────────────────

class _OtpStep extends StatelessWidget {
  final TextEditingController otpController;

  const _OtpStep({super.key, required this.otpController});

  @override
  Widget build(BuildContext context) {
    final defaultPinTheme = PinTheme(
      width: 52,
      height: 60,
      textStyle: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
      decoration: BoxDecoration(
        color: AppTheme.cardDark,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF2A382A)),
      ),
    );
    final focusedPinTheme = defaultPinTheme.copyDecorationWith(
      border: Border.all(color: AppTheme.primary, width: 2),
      boxShadow: [const BoxShadow(color: AppTheme.primaryGlow, blurRadius: 10)],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Enter OTP', style: GoogleFonts.poppins(
          fontSize: 34, fontWeight: FontWeight.w800, color: AppTheme.textPrimary,
        )),
        const SizedBox(height: 8),
        Text('We sent a 6-digit code to your phone', style: GoogleFonts.poppins(
          fontSize: 15, color: AppTheme.textSecondary,
        )),
        const SizedBox(height: 44),
        Center(
          child: Pinput(
            controller: otpController,
            length: 6,
            defaultPinTheme: defaultPinTheme,
            focusedPinTheme: focusedPinTheme,
            autofocus: true,
          ),
        ),
      ],
    );
  }
}

// ─── Shared Widgets ──────────────────────────────────────────────────────────

class _GlassInput extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final IconData icon;
  final TextInputType? keyboardType;
  final Widget? prefix;

  const _GlassInput({
    required this.controller,
    required this.hint,
    required this.icon,
    this.keyboardType,
    this.prefix,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: TextField(
          controller: controller,
          keyboardType: keyboardType,
          style: GoogleFonts.poppins(color: AppTheme.textPrimary, fontSize: 16),
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: prefix != null
                ? Padding(
                    padding: const EdgeInsets.only(left: 16, top: 16),
                    child: prefix,
                  )
                : Icon(icon, color: AppTheme.textSecondary),
          ),
        ),
      ),
    );
  }
}

class _RoleChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _RoleChip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: selected ? AppTheme.primary.withOpacity(0.15) : AppTheme.cardDark,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? AppTheme.primary : const Color(0xFF2A382A),
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Center(
            child: Text(label, style: GoogleFonts.poppins(
              color: selected ? AppTheme.primary : AppTheme.textSecondary,
              fontWeight: selected ? FontWeight.bold : FontWeight.normal,
            )),
          ),
        ),
      ),
    );
  }
}

class _GlowButton extends StatelessWidget {
  final String label;
  final bool isLoading;
  final VoidCallback onPressed;

  const _GlowButton({required this.label, required this.isLoading, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: isLoading ? null : onPressed,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: 62,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isLoading
                ? [AppTheme.cardDark, AppTheme.cardDark]
                : [AppTheme.primary, AppTheme.primaryDark],
          ),
          borderRadius: BorderRadius.circular(18),
          boxShadow: isLoading ? [] : [
            BoxShadow(color: AppTheme.primaryGlow, blurRadius: 24, spreadRadius: 2),
          ],
        ),
        child: Center(
          child: isLoading
              ? const SizedBox(width: 24, height: 24,
                  child: CircularProgressIndicator(color: AppTheme.primary, strokeWidth: 2))
              : Text(label, style: GoogleFonts.poppins(
                  fontSize: 17, fontWeight: FontWeight.w700, color: Colors.black,
                )),
        ),
      ),
    );
  }
}

// ─── Floating Orbs Animation ─────────────────────────────────────────────────

class _FloatingOrbs extends StatelessWidget {
  final Animation<double> animation;
  const _FloatingOrbs({required this.animation});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (_, __) {
        final t = animation.value;
        return Stack(
          children: [
            Positioned(
              top: -60 + 40 * t,
              right: -80 + 30 * sin(t * pi),
              child: _Orb(size: 280, color: AppTheme.primary.withOpacity(0.07)),
            ),
            Positioned(
              bottom: 100 + 30 * t,
              left: -60 + 20 * cos(t * pi),
              child: _Orb(size: 200, color: AppTheme.primaryDark.withOpacity(0.06)),
            ),
            Positioned(
              top: 250 + 20 * t,
              left: 60,
              child: _Orb(size: 120, color: AppTheme.primary.withOpacity(0.04)),
            ),
          ],
        );
      },
    );
  }
}

class _Orb extends StatelessWidget {
  final double size;
  final Color color;
  const _Orb({required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
      ),
    );
  }
}
