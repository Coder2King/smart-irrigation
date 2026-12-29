import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_irrigation/providers/device_provider.dart';
import 'package:smart_irrigation/providers/theme_provider.dart';
import 'package:smart_irrigation/theme/app_theme.dart';

class DevicePairingScreen extends ConsumerStatefulWidget {
  final String deviceName;
  final VoidCallback? onPaired;
  final VoidCallback? onSkip;

  const DevicePairingScreen({
    super.key,
    required this.deviceName,
    this.onPaired,
    this.onSkip,
  });

  @override
  ConsumerState<DevicePairingScreen> createState() => _DevicePairingScreenState();
}

class _DevicePairingScreenState extends ConsumerState<DevicePairingScreen> {
  Timer? _uiTimer;
  Duration _remaining = Duration.zero;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(devicePairingProvider.notifier).generateCode(widget.deviceName);
    });
  }

  @override
  void dispose() {
    _uiTimer?.cancel();
    super.dispose();
  }

  void _startTimer(DateTime expiresAt) {
    _uiTimer?.cancel();
    _uiTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      final rem = expiresAt.difference(DateTime.now());
      if (mounted) setState(() => _remaining = rem.isNegative ? Duration.zero : rem);
    });
  }

  String get _timerText {
    final m = _remaining.inMinutes;
    final s = _remaining.inSeconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final isDark  = ref.watch(isDarkModeProvider);
    final pairing = ref.watch(devicePairingProvider);

    final surface  = isDark ? DarkColors.surface         : LightColors.surface;
    final border   = isDark ? DarkColors.border          : LightColors.border;
    final elevated = isDark ? DarkColors.surfaceElevated : LightColors.surfaceElevated;
    final textPri  = isDark ? DarkColors.textPrimary     : LightColors.textPrimary;
    final textMut  = isDark ? DarkColors.textMuted       : LightColors.textMuted;
    final hi       = isDark ? DarkColors.highlight       : LightColors.highlight;

    // Start countdown once we have an expiry time
    if (pairing.expiresAt != null && _remaining == Duration.zero) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _startTimer(pairing.expiresAt!));
    }

    // Notify parent when paired
    if (pairing.status == PairingStatus.paired) {
      WidgetsBinding.instance.addPostFrameCallback((_) => widget.onPaired?.call());
    }

    return Scaffold(
      backgroundColor: isDark ? DarkColors.background : LightColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.close_rounded, color: textMut),
          onPressed: () {
            ref.read(devicePairingProvider.notifier).reset();
            Navigator.of(context).pop();
          },
        ),
        title: Text('Link Device',
          style: TextStyle(color: textPri, fontWeight: FontWeight.w700, fontSize: 17)),
        centerTitle: true,
        actions: [
          if (widget.onSkip != null)
            TextButton(
              onPressed: widget.onSkip,
              child: Text('Skip', style: TextStyle(color: textMut, fontSize: 14)),
            ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 40),
          child: Column(
            children: [
              const SizedBox(height: 12),

              // Status icon
              _StatusIcon(status: pairing.status, hi: hi, isDark: isDark),
              const SizedBox(height: 20),

              // Title & subtitle
              Text(
                _titleFor(pairing.status),
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: textPri, letterSpacing: -0.5),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                _subtitleFor(pairing.status, widget.deviceName),
                style: TextStyle(color: textMut, fontSize: 14, height: 1.5),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),

              // Code display
              if (pairing.code != null && pairing.status != PairingStatus.error) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: pairing.status == PairingStatus.paired
                        ? AppColors.emerald.withValues(alpha: 0.5)
                        : hi.withValues(alpha: 0.25),
                      width: 1.5,
                    ),
                    boxShadow: isDark ? [] : [
                      BoxShadow(color: Colors.black.withValues(alpha: 0.06),
                        blurRadius: 24, offset: const Offset(0, 8)),
                    ],
                  ),
                  child: Column(
                    children: [
                      Text('PAIRING CODE',
                        style: TextStyle(color: textMut, fontSize: 11,
                          fontWeight: FontWeight.w700, letterSpacing: 1.5)),
                      const SizedBox(height: 16),
                      _CodeDisplay(
                        code: pairing.code!,
                        isDark: isDark,
                        hi: pairing.status == PairingStatus.paired
                          ? AppColors.emerald : hi,
                        surface: elevated,
                        textPri: textPri,
                        active: pairing.status == PairingStatus.waiting,
                      ),
                      const SizedBox(height: 16),

                      // Timer / status row
                      if (pairing.status == PairingStatus.waiting)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.timer_outlined, size: 14, color: textMut),
                            const SizedBox(width: 6),
                            Text('Expires in $_timerText',
                              style: TextStyle(color: textMut, fontSize: 12)),
                          ],
                        ),
                      if (pairing.status == PairingStatus.paired)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.check_circle_rounded,
                              size: 16, color: AppColors.emerald),
                            const SizedBox(width: 6),
                            const Text('Device linked successfully!',
                              style: TextStyle(color: AppColors.emerald,
                                fontSize: 13, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      if (pairing.status == PairingStatus.expired)
                        const Text('Code expired',
                          style: TextStyle(color: AppColors.critical,
                            fontSize: 13, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
              ],

              // Error banner
              if (pairing.status == PairingStatus.error && pairing.error != null) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.critical.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.critical.withValues(alpha: 0.3)),
                  ),
                  child: Row(children: [
                    const Icon(Icons.error_outline_rounded, color: AppColors.critical, size: 18),
                    const SizedBox(width: 10),
                    Expanded(child: Text(pairing.error!,
                      style: const TextStyle(color: AppColors.critical, fontSize: 13))),
                  ]),
                ),
                const SizedBox(height: 24),
              ],

              // Instructions card (shown while waiting)
              if (pairing.status == PairingStatus.waiting) ...[
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: elevated,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Icon(Icons.info_outline_rounded, color: hi, size: 16),
                        const SizedBox(width: 8),
                        Text('How to link your ESP32',
                          style: TextStyle(color: textPri, fontWeight: FontWeight.w700, fontSize: 13)),
                      ]),
                      const SizedBox(height: 14),
                      _Step(num: '1', text: 'Power on your ESP32 controller.', textMut: textMut, hi: hi),
                      const SizedBox(height: 10),
                      _Step(num: '2', text: 'In your ESP32 firmware, call:\nFirebase.read("device_pairing/<code>")\nto get your user UID.', textMut: textMut, hi: hi),
                      const SizedBox(height: 10),
                      _Step(num: '3', text: 'Set status to "active" in the same node.\nThe app detects this automatically.', textMut: textMut, hi: hi),
                      const SizedBox(height: 10),
                      _Step(num: '4', text: 'Start writing telemetry to:\nusers/<uid>/telemetry/latest', textMut: textMut, hi: hi),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
              ],

              // Action buttons
              if (pairing.status == PairingStatus.waiting)
                SizedBox(
                  width: double.infinity, height: 48,
                  child: OutlinedButton.icon(
                    onPressed: () => ref.read(devicePairingProvider.notifier)
                        .generateCode(widget.deviceName),
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Generate New Code'),
                  ),
                ),

              if (pairing.status == PairingStatus.expired || pairing.status == PairingStatus.error)
                SizedBox(
                  width: double.infinity, height: 52,
                  child: ElevatedButton.icon(
                    onPressed: () => ref.read(devicePairingProvider.notifier)
                        .generateCode(widget.deviceName),
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Try Again'),
                  ),
                ),

              if (pairing.status == PairingStatus.paired)
                SizedBox(
                  width: double.infinity, height: 52,
                  child: ElevatedButton(
                    onPressed: () {
                      widget.onPaired?.call();
                      Navigator.of(context).pop(true);
                    },
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.emerald),
                    child: const Text('Continue'),
                  ),
                ),

              // Loading indicator
              if (pairing.status == PairingStatus.idle) ...[
                const SizedBox(height: 40),
                CircularProgressIndicator(color: hi),
                const SizedBox(height: 16),
                Text('Generating pairing code…', style: TextStyle(color: textMut, fontSize: 13)),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _titleFor(PairingStatus s) {
    switch (s) {
      case PairingStatus.idle:    return 'Preparing…';
      case PairingStatus.waiting: return 'Enter this code on your device';
      case PairingStatus.paired:  return 'Device linked!';
      case PairingStatus.expired: return 'Code expired';
      case PairingStatus.error:   return 'Something went wrong';
    }
  }

  String _subtitleFor(PairingStatus s, String name) {
    switch (s) {
      case PairingStatus.idle:    return 'Setting up a secure pairing code…';
      case PairingStatus.waiting: return 'Enter this 6-digit code in your ESP32 firmware\nor paste it into the serial console.';
      case PairingStatus.paired:  return '"$name" is now linked to your account\nand will sync data to Firebase.';
      case PairingStatus.expired: return 'The code is no longer valid.\nGenerate a new one and try again.';
      case PairingStatus.error:   return 'Could not connect to Firebase.\nCheck your internet connection.';
    }
  }
}

// ── Status icon with animation ────────────────────────────────────────────────
class _StatusIcon extends StatelessWidget {
  final PairingStatus status;
  final Color hi;
  final bool isDark;
  const _StatusIcon({required this.status, required this.hi, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final (icon, color) = switch (status) {
      PairingStatus.paired  => (Icons.link_rounded,          AppColors.emerald),
      PairingStatus.expired => (Icons.timer_off_rounded,     AppColors.warning),
      PairingStatus.error   => (Icons.error_outline_rounded, AppColors.critical),
      _                     => (Icons.developer_board_rounded, hi),
    };

    return Container(
      width: 64, height: 64,
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.18 : 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Icon(icon, color: color, size: 30),
    );
  }
}

// ── 6-digit code boxes ────────────────────────────────────────────────────────
class _CodeDisplay extends StatelessWidget {
  final String code;
  final Color hi, surface, textPri;
  final bool isDark, active;
  const _CodeDisplay({required this.code, required this.hi, required this.surface,
    required this.textPri, required this.isDark, required this.active});

  @override
  Widget build(BuildContext context) {
    final digits = code.padLeft(6, '0').split('');
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (int i = 0; i < 6; i++) ...[
          _DigitBox(digit: digits[i], hi: hi, surface: surface,
            textPri: textPri, isDark: isDark, active: active),
          if (i == 2) const SizedBox(width: 14),  // gap between groups
          if (i != 2 && i != 5) const SizedBox(width: 8),
        ],
      ],
    );
  }
}

class _DigitBox extends StatelessWidget {
  final String digit;
  final Color hi, surface, textPri;
  final bool isDark, active;
  const _DigitBox({required this.digit, required this.hi, required this.surface,
    required this.textPri, required this.isDark, required this.active});

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 300),
    width: 44, height: 56,
    decoration: BoxDecoration(
      color: active ? hi.withValues(alpha: isDark ? 0.15 : 0.08) : surface,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(
        color: active ? hi.withValues(alpha: 0.4) : hi.withValues(alpha: 0.2),
        width: active ? 1.5 : 1,
      ),
    ),
    child: Center(
      child: Text(digit,
        style: TextStyle(
          fontSize: 26, fontWeight: FontWeight.w900,
          color: active ? hi : textPri.withValues(alpha: 0.6),
          letterSpacing: -0.5,
        ),
      ),
    ),
  );
}

// ── Instruction step ──────────────────────────────────────────────────────────
class _Step extends StatelessWidget {
  final String num, text;
  final Color textMut, hi;
  const _Step({required this.num, required this.text, required this.textMut, required this.hi});

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        width: 22, height: 22,
        margin: const EdgeInsets.only(top: 1),
        decoration: BoxDecoration(
          color: hi.withValues(alpha: 0.15),
          shape: BoxShape.circle,
        ),
        child: Center(
          child: Text(num,
            style: TextStyle(color: hi, fontSize: 11, fontWeight: FontWeight.w800)),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Text(text,
          style: TextStyle(color: textMut, fontSize: 12.5, height: 1.5)),
      ),
    ],
  );
}
