import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_irrigation/providers/auth_provider.dart';
import 'package:smart_irrigation/providers/theme_provider.dart';
import 'package:smart_irrigation/theme/app_theme.dart';

class VerifyEmailScreen extends ConsumerStatefulWidget {
  const VerifyEmailScreen({super.key});

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen> {
  bool _resending = false;
  bool _checking  = false;
  String? _message;
  bool _isError = false;

  Future<void> _resend() async {
    setState(() { _resending = true; _message = null; });
    try {
      await ref.read(authNotifierProvider.notifier).resendVerification();
      if (mounted) setState(() { _message = 'Verification email sent — check your inbox.'; _isError = false; });
    } catch (_) {
      if (mounted) setState(() { _message = 'Failed to resend. Please wait a moment and try again.'; _isError = true; });
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  Future<void> _checkVerified() async {
    setState(() { _checking = true; _message = null; });
    try {
      await FirebaseAuth.instance.currentUser?.reload();
      final user = FirebaseAuth.instance.currentUser;
      if (user != null && user.emailVerified) {
        // authStateProvider will emit a new value; GoRouter handles the redirect automatically.
        ref.invalidate(authStateProvider);
      } else {
        if (mounted) setState(() { _message = 'Email not verified yet. Please click the link in your inbox.'; _isError = true; });
      }
    } catch (_) {
      if (mounted) setState(() { _message = 'Could not check verification status. Try again.'; _isError = true; });
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _signOut() async {
    await ref.read(authNotifierProvider.notifier).signOut();
  }

  @override
  Widget build(BuildContext context) {
    final isDark  = ref.watch(isDarkModeProvider);
    final bg      = isDark ? DarkColors.background  : LightColors.background;
    final surface = isDark ? DarkColors.surface      : LightColors.surface;
    final border  = isDark ? DarkColors.border       : LightColors.border;
    final textPri = isDark ? DarkColors.textPrimary  : LightColors.textPrimary;
    final textMut = isDark ? DarkColors.textMuted    : LightColors.textMuted;
    final hi      = isDark ? DarkColors.highlight    : LightColors.highlight;

    final email = FirebaseAuth.instance.currentUser?.email ?? '';

    return Scaffold(
      backgroundColor: bg,
      body: Stack(
        children: [
          Positioned(
            top: -120, right: -120,
            child: Container(
              width: 360, height: 360,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [
                  hi.withValues(alpha: isDark ? 0.09 : 0.10),
                  hi.withValues(alpha: 0),
                ]),
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(
                    children: [
                      // Brand mark
                      Container(
                        width: 72, height: 72,
                        decoration: BoxDecoration(
                          color: hi.withValues(alpha: isDark ? 0.15 : 0.12),
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(color: hi.withValues(alpha: 0.25), width: 1.5),
                        ),
                        child: Icon(Icons.mark_email_unread_outlined, color: hi, size: 34),
                      ),
                      const SizedBox(height: 16),
                      Text('Smart Irrigation',
                        style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: textPri, letterSpacing: -0.8)),
                      const SizedBox(height: 4),
                      Text('Greenhouse Management System',
                        style: TextStyle(fontSize: 13, color: textMut, letterSpacing: 0.2)),
                      const SizedBox(height: 36),

                      // Card
                      Container(
                        padding: const EdgeInsets.all(36),
                        decoration: BoxDecoration(
                          color: surface,
                          borderRadius: BorderRadius.circular(28),
                          border: isDark ? Border.all(color: border) : null,
                          boxShadow: isDark ? [] : [
                            BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 32, offset: const Offset(0, 12)),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text('Verify your email',
                              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: textPri, letterSpacing: -0.5)),
                            const SizedBox(height: 4),
                            Text("We've sent a verification link to:",
                              style: TextStyle(color: textMut, fontSize: 14)),
                            const SizedBox(height: 10),

                            // Email pill
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                              decoration: BoxDecoration(
                                color: hi.withValues(alpha: isDark ? 0.12 : 0.08),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: hi.withValues(alpha: 0.25)),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.mail_outline_rounded, size: 16, color: hi),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(email,
                                      style: TextStyle(color: textPri, fontWeight: FontWeight.w600, fontSize: 14),
                                      overflow: TextOverflow.ellipsis),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),

                            Text(
                              'Click the link in your email to activate your account, then tap the button below.',
                              style: TextStyle(color: textMut, fontSize: 13, height: 1.5),
                            ),
                            const SizedBox(height: 28),

                            // Message banner
                            if (_message != null) ...[
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                                decoration: BoxDecoration(
                                  color: (_isError ? AppColors.critical : AppColors.emerald).withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: (_isError ? AppColors.critical : AppColors.emerald).withValues(alpha: 0.3)),
                                ),
                                child: Text(_message!,
                                  style: TextStyle(
                                    color: _isError ? AppColors.critical : AppColors.emerald,
                                    fontSize: 13, fontWeight: FontWeight.w500)),
                              ),
                              const SizedBox(height: 16),
                            ],

                            // Primary CTA
                            SizedBox(
                              width: double.infinity, height: 52,
                              child: ElevatedButton(
                                onPressed: _checking ? null : _checkVerified,
                                child: _checking
                                  ? const SizedBox(width: 20, height: 20,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                  : const Text("I've verified my email"),
                              ),
                            ),
                            const SizedBox(height: 12),

                            // Resend
                            SizedBox(
                              width: double.infinity, height: 48,
                              child: OutlinedButton(
                                onPressed: _resending ? null : _resend,
                                child: _resending
                                  ? SizedBox(width: 18, height: 18,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: hi))
                                  : const Text('Resend verification email'),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Back to login
                      const SizedBox(height: 24),
                      GestureDetector(
                        onTap: _signOut,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.arrow_back_rounded, size: 15, color: textMut),
                            const SizedBox(width: 6),
                            Text('Back to login',
                              style: TextStyle(fontSize: 14, color: textMut, fontWeight: FontWeight.w500)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
