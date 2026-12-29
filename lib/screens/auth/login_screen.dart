import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:smart_irrigation/providers/auth_provider.dart';
import 'package:smart_irrigation/providers/theme_provider.dart';
import 'package:smart_irrigation/theme/app_theme.dart';
import 'package:smart_irrigation/screens/auth/widgets/auth_text_field.dart';
import 'package:smart_irrigation/screens/auth/widgets/auth_shared.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey      = GlobalKey<FormState>();
  final _emailCtrl    = TextEditingController();
  final _passwordCtrl = TextEditingController();

  bool    _loading = false;
  String? _error;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() { _loading = true; _error = null; });
    try {
      await ref.read(authNotifierProvider.notifier).signIn(_emailCtrl.text, _passwordCtrl.text);
    } on Exception catch (e) {
      setState(() => _error = _friendly(e.toString()));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _friendly(String raw) {
    if (raw.contains('user-not-found'))        return 'No account found for this email.';
    if (raw.contains('wrong-password'))        return 'Incorrect password. Please try again.';
    if (raw.contains('invalid-credential'))    return 'Invalid email or password.';
    if (raw.contains('invalid-email'))         return 'Please enter a valid email address.';
    if (raw.contains('too-many-requests'))     return 'Too many attempts. Please wait and try again.';
    if (raw.contains('network-request-failed')) return 'No internet connection.';
    return 'Sign in failed. Please try again.';
  }

  @override
  Widget build(BuildContext context) {
    final isDark   = ref.watch(isDarkModeProvider);
    final bg       = isDark ? DarkColors.background     : LightColors.background;
    final surface  = isDark ? DarkColors.surface         : LightColors.surface;
    final border   = isDark ? DarkColors.border          : LightColors.border;
    final textPri  = isDark ? DarkColors.textPrimary     : LightColors.textPrimary;
    final textMut  = isDark ? DarkColors.textMuted       : LightColors.textMuted;
    final hi       = isDark ? DarkColors.highlight       : LightColors.highlight;

    return Scaffold(
      backgroundColor: bg,
      body: Stack(
        children: [
          // Subtle botanical glow decoration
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
          if (!isDark) Positioned(
            bottom: -80, left: -80,
            child: Container(
              width: 280, height: 280,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [
                  AppColors.water.withValues(alpha: 0.07),
                  AppColors.water.withValues(alpha: 0),
                ]),
              ),
            ),
          ),

          // Main content
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(
                    children: [

                      // ── Brand header ────────────────────────────────────
                      _BrandHeader(isDark: isDark, hi: hi, textPri: textPri, textMut: textMut),
                      const SizedBox(height: 36),

                      // ── Login card ──────────────────────────────────────
                      Container(
                        padding: const EdgeInsets.all(36),
                        decoration: BoxDecoration(
                          color: surface,
                          borderRadius: BorderRadius.circular(28),
                          border: isDark ? Border.all(color: border) : null,
                          boxShadow: isDark ? [] : [
                            BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 32, offset: const Offset(0, 12)),
                            BoxShadow(color: hi.withValues(alpha: 0.04), blurRadius: 20, offset: const Offset(0, 4)),
                          ],
                        ),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text('Welcome back',
                                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: textPri, letterSpacing: -0.5)),
                              const SizedBox(height: 4),
                              Text('Sign in to your greenhouse dashboard',
                                style: TextStyle(color: textMut, fontSize: 14)),
                              const SizedBox(height: 28),

                              AuthTextField(
                                label: 'Email',
                                hint: 'you@greenhouse.com',
                                prefixIcon: Icons.mail_outline_rounded,
                                controller: _emailCtrl,
                                keyboardType: TextInputType.emailAddress,
                                validator: (v) {
                                  if (v == null || v.trim().isEmpty) return 'Email is required';
                                  if (!v.contains('@')) return 'Enter a valid email';
                                  return null;
                                },
                              ),
                              const SizedBox(height: 16),

                              AuthTextField(
                                label: 'Password',
                                hint: 'Your password',
                                prefixIcon: Icons.lock_outline_rounded,
                                controller: _passwordCtrl,
                                isPassword: true,
                                validator: (v) =>
                                  (v == null || v.isEmpty) ? 'Password is required' : null,
                              ),

                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: () => _showForgotDialog(context, isDark, surface, textPri, textMut, hi, border),
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(vertical: 8),
                                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  child: Text('Forgot password?',
                                    style: TextStyle(fontSize: 13, color: isDark ? DarkColors.highlightDim : hi)),
                                ),
                              ),

                              if (_error != null) ...[
                                ErrorBanner(message: _error!, color: AppColors.critical),
                                const SizedBox(height: 16),
                              ],

                              SizedBox(
                                width: double.infinity,
                                height: 52,
                                child: ElevatedButton(
                                  onPressed: _loading ? null : _signIn,
                                  child: _loading
                                    ? const SizedBox(width: 20, height: 20,
                                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                    : const Text('Sign In'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // ── Switch to signup ─────────────────────────────────
                      const SizedBox(height: 28),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text("Don't have an account? ",
                            style: TextStyle(fontSize: 14, color: textMut)),
                          GestureDetector(
                            onTap: () => context.go('/signup'),
                            child: Text('Sign up',
                              style: TextStyle(fontSize: 14, color: hi, fontWeight: FontWeight.w600)),
                          ),
                        ],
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

  void _showForgotDialog(BuildContext context, bool isDark, Color surface,
      Color textPri, Color textMut, Color hi, Color border) {
    final ctrl = TextEditingController(text: _emailCtrl.text);
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Reset password',
          style: TextStyle(color: textPri, fontWeight: FontWeight.w600, fontSize: 18)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("We'll send a reset link to your email.",
              style: TextStyle(color: textMut, fontSize: 13)),
            const SizedBox(height: 16),
            TextField(
              controller: ctrl,
              keyboardType: TextInputType.emailAddress,
              style: TextStyle(color: textPri, fontSize: 14),
              decoration: InputDecoration(
                hintText: 'you@greenhouse.com',
                hintStyle: TextStyle(color: textMut.withValues(alpha: 0.5)),
                prefixIcon: Icon(Icons.mail_outline_rounded, color: textMut, size: 18),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: TextStyle(color: textMut)),
          ),
          TextButton(
            onPressed: () async {
              final email = ctrl.text.trim();
              if (email.isEmpty) return;
              Navigator.pop(context);
              try {
                await ref.read(authNotifierProvider.notifier).sendPasswordReset(email);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: const Text('Reset link sent — check your inbox'),
                    backgroundColor: hi,
                  ));
                }
              } catch (_) {}
            },
            child: Text('Send link',
              style: TextStyle(color: hi, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}

class _BrandHeader extends StatelessWidget {
  final bool isDark;
  final Color hi;
  final Color textPri;
  final Color textMut;

  const _BrandHeader({required this.isDark, required this.hi, required this.textPri, required this.textMut});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 72, height: 72,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [hi, hi.withValues(alpha: 0.7)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(color: hi.withValues(alpha: 0.35), blurRadius: 20, offset: const Offset(0, 6)),
            ],
          ),
          child: const Icon(Icons.water_drop_rounded, color: Colors.white, size: 34),
        ),
        const SizedBox(height: 16),
        Text('Aquora',
          style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: textPri, letterSpacing: -1.0)),
        const SizedBox(height: 4),
        Text('Smart Irrigation Platform',
          style: TextStyle(fontSize: 13, color: textMut, letterSpacing: 0.2)),
      ],
    );
  }
}
