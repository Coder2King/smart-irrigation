import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:smart_irrigation/providers/auth_provider.dart';
import 'package:smart_irrigation/providers/theme_provider.dart';
import 'package:smart_irrigation/theme/app_theme.dart';
import 'package:smart_irrigation/screens/auth/widgets/auth_text_field.dart';
import 'package:smart_irrigation/screens/auth/widgets/auth_shared.dart';
import 'package:smart_irrigation/screens/auth/widgets/password_strength.dart';

class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key});

  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends ConsumerState<SignupScreen> {
  final _formKey         = GlobalKey<FormState>();
  final _nameCtrl        = TextEditingController();
  final _emailCtrl       = TextEditingController();
  final _passwordCtrl    = TextEditingController();
  final _confirmCtrl     = TextEditingController();

  bool    _loading = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _signup() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() { _loading = true; _error = null; });
    try {
      await ref.read(authNotifierProvider.notifier).signUp(
        _emailCtrl.text,
        _passwordCtrl.text,
        _nameCtrl.text.trim(),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: const Text('Account created — check your email to verify.'),
          backgroundColor: AppColors.emerald,
        ));
        context.go('/verify-email');
      }
    } on Exception catch (e) {
      setState(() => _error = _friendly(e.toString()));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _friendly(String raw) {
    if (raw.contains('email-already-in-use')) return 'An account with this email already exists.';
    if (raw.contains('invalid-email'))         return 'Please enter a valid email address.';
    if (raw.contains('weak-password'))         return 'Password must be at least 6 characters.';
    if (raw.contains('network-request-failed')) return 'No internet connection.';
    return 'Sign up failed. Please try again.';
  }

  @override
  Widget build(BuildContext context) {
    final isDark  = ref.watch(isDarkModeProvider);
    final bg      = isDark ? DarkColors.background  : LightColors.background;
    final surface = isDark ? DarkColors.surface       : LightColors.surface;
    final border  = isDark ? DarkColors.border        : LightColors.border;
    final textPri = isDark ? DarkColors.textPrimary   : LightColors.textPrimary;
    final textMut = isDark ? DarkColors.textMuted     : LightColors.textMuted;
    final hi      = isDark ? DarkColors.highlight     : LightColors.highlight;

    final password  = _passwordCtrl.text;
    final confirm   = _confirmCtrl.text;
    final passMatch = confirm.isNotEmpty && password == confirm;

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

                      // ── Brand header (same as login) ─────────────────────
                      _BrandHeader(isDark: isDark, hi: hi, textPri: textPri, textMut: textMut),
                      const SizedBox(height: 36),

                      // ── Signup card ──────────────────────────────────────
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
                              Text('Create Account',
                                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: textPri, letterSpacing: -0.5)),
                              const SizedBox(height: 4),
                              Text('Join the smart agriculture network',
                                style: TextStyle(color: textMut, fontSize: 14)),
                              const SizedBox(height: 28),

                              AuthTextField(
                                label: 'Full Name',
                                hint: 'Ahmad Ibrahim',
                                prefixIcon: Icons.person_outline_rounded,
                                controller: _nameCtrl,
                                validator: (v) =>
                                  (v == null || v.trim().isEmpty) ? 'Name is required' : null,
                              ),
                              const SizedBox(height: 16),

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
                                hint: 'Min. 8 characters',
                                prefixIcon: Icons.lock_outline_rounded,
                                controller: _passwordCtrl,
                                isPassword: true,
                                onChanged: (_) => setState(() {}),
                                validator: (v) {
                                  if (v == null || v.isEmpty) return 'Password is required';
                                  if (v.length < 6) return 'Minimum 6 characters';
                                  return null;
                                },
                              ),
                              PasswordStrengthBar(password: password),
                              const SizedBox(height: 16),

                              AuthTextField(
                                label: 'Confirm Password',
                                hint: 'Repeat your password',
                                prefixIcon: Icons.lock_outline_rounded,
                                controller: _confirmCtrl,
                                isPassword: true,
                                onChanged: (_) => setState(() {}),
                                validator: (v) {
                                  if (v == null || v.isEmpty) return 'Please confirm your password';
                                  if (v != password) return 'Passwords do not match';
                                  return null;
                                },
                              ),

                              if (confirm.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Icon(
                                      passMatch ? Icons.check_circle_rounded : Icons.cancel_rounded,
                                      size: 15,
                                      color: passMatch ? AppColors.emerald : AppColors.critical,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      passMatch ? 'Passwords match' : 'Passwords do not match',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: passMatch ? AppColors.emerald : AppColors.critical,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ],

                              const SizedBox(height: 24),

                              if (_error != null) ...[
                                ErrorBanner(message: _error!, color: AppColors.critical),
                                const SizedBox(height: 16),
                              ],

                              SizedBox(
                                width: double.infinity,
                                height: 52,
                                child: ElevatedButton(
                                  onPressed: _loading ? null : _signup,
                                  child: _loading
                                    ? const SizedBox(width: 20, height: 20,
                                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                    : const Text('Create Account'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // ── Switch to login ──────────────────────────────────
                      const SizedBox(height: 28),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text('Already have an account? ',
                            style: TextStyle(fontSize: 14, color: textMut)),
                          GestureDetector(
                            onTap: () => context.go('/login'),
                            child: Text('Sign in',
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
