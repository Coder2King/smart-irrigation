import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/calibration_model.dart';
import '../../providers/calibration_provider.dart';
import '../../providers/telemetry_provider.dart';
import '../../providers/theme_provider.dart';
import '../../theme/app_theme.dart';

/// Two-step wizard: record the live raw ADC reading with the sensor in open
/// air / completely dry soil ("Dry", 0%), then again fully pushed into soil
/// soaked with water ("Wet", 100%). Saves a linear raw -> % mapping to
/// `users/{uid}/config/calibration/soil1`, which the gateway firmware polls
/// and applies — no reflash needed.
class SoilCalibrationScreen extends ConsumerStatefulWidget {
  const SoilCalibrationScreen({super.key});

  @override
  ConsumerState<SoilCalibrationScreen> createState() => _SoilCalibrationScreenState();
}

class _SoilCalibrationScreenState extends ConsumerState<SoilCalibrationScreen> {
  int? _dryRaw;
  int? _wetRaw;
  bool _saving = false;
  bool _loadedExisting = false;

  void _loadExisting(SoilCalibration cal) {
    if (_loadedExisting || !cal.isCalibrated) return;
    _loadedExisting = true;
    setState(() {
      _dryRaw = cal.dryRaw;
      _wetRaw = cal.wetRaw;
    });
  }

  void _recordDry() {
    final raw = ref.read(telemetryProvider).value?.soilRaw;
    if (raw == null) return;
    setState(() => _dryRaw = raw);
  }

  void _recordWet() {
    final raw = ref.read(telemetryProvider).value?.soilRaw;
    if (raw == null) return;
    setState(() => _wetRaw = raw);
  }

  Future<void> _save() async {
    final dry = _dryRaw;
    final wet = _wetRaw;
    if (dry == null || wet == null) {
      _showSnack('Record both the Dry and Wet points before saving.', isError: true);
      return;
    }
    if (dry == wet) {
      _showSnack('Dry and Wet readings are identical — check the sensor and try again.', isError: true);
      return;
    }

    setState(() => _saving = true);
    try {
      await ref.read(calibrationNotifierProvider.notifier).saveSoilCalibration(
            SoilCalibration(dryRaw: dry, wetRaw: wet),
          );
      if (mounted) _showSnack('Soil calibration saved!');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: isError ? AppColors.critical : AppColors.emerald,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = ref.watch(isDarkModeProvider);

    ref.listen(calibrationProvider, (previous, next) {
      final cal = next.value?.soil1;
      if (cal != null) _loadExisting(cal);
    });

    final soilRaw = ref.watch(telemetryProvider).value?.soilRaw;

    final surface = isDark ? DarkColors.surface         : LightColors.surface;
    final border  = isDark ? DarkColors.border          : LightColors.border;
    final textPri = isDark ? DarkColors.textPrimary     : LightColors.textPrimary;
    final textMut = isDark ? DarkColors.textMuted       : LightColors.textMuted;
    final hi      = isDark ? DarkColors.highlight       : LightColors.highlight;

    return Scaffold(
      backgroundColor: isDark ? DarkColors.background : LightColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text('Soil Moisture Calibration',
            style: TextStyle(color: textPri, fontWeight: FontWeight.w700, fontSize: 17)),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: hi.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: hi.withValues(alpha: 0.2)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.eco_outlined, color: hi, size: 20),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Record two reference points: hold the sensor in open air '
                        '(or completely dry soil) for "Dry", then push it fully '
                        'into soil soaked with water for "Wet". Readings in between '
                        'are mapped to a 0-100% moisture scale.',
                        style: TextStyle(color: textPri, fontSize: 12.5, height: 1.5),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              if (soilRaw == null)
                _WarningBanner(
                  text: 'Raw soil sensor data is unavailable. Reflash the ESP32 '
                      'field node with the latest firmware and make sure live '
                      'telemetry is streaming before calibrating.',
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: border),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.sensors_rounded, color: AppColors.emerald, size: 20),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Live raw sensor value',
                                style: TextStyle(color: textMut, fontSize: 11, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 2),
                            Text('$soilRaw',
                                style: TextStyle(color: textPri, fontSize: 18, fontWeight: FontWeight.w800)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 24),

              Text('CALIBRATION POINTS',
                  style: TextStyle(color: textMut, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
              const SizedBox(height: 12),

              _SoilStepTile(
                index: 1,
                title: 'Dry (0%)',
                instructions: 'Hold the sensor in open air, or push it into '
                    'completely dry soil, then tap Record.',
                recordedRaw: _dryRaw,
                canRecord: soilRaw != null,
                isDark: isDark,
                hi: hi,
                onRecord: _recordDry,
              ),
              const SizedBox(height: 10),
              _SoilStepTile(
                index: 2,
                title: 'Wet (100%)',
                instructions: 'Push the sensor fully into soil soaked with '
                    'water (or submerge it in water), then tap Record.',
                recordedRaw: _wetRaw,
                canRecord: soilRaw != null,
                isDark: isDark,
                hi: hi,
                onRecord: _recordWet,
              ),

              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          width: 18, height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('Save Calibration', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SoilStepTile extends StatelessWidget {
  final int index;
  final String title;
  final String instructions;
  final int? recordedRaw;
  final bool canRecord;
  final bool isDark;
  final Color hi;
  final VoidCallback onRecord;

  const _SoilStepTile({
    required this.index,
    required this.title,
    required this.instructions,
    required this.recordedRaw,
    required this.canRecord,
    required this.isDark,
    required this.hi,
    required this.onRecord,
  });

  @override
  Widget build(BuildContext context) {
    final surface = isDark ? DarkColors.surface : LightColors.surface;
    final border  = isDark ? DarkColors.border  : LightColors.border;
    final textPri = isDark ? DarkColors.textPrimary : LightColors.textPrimary;
    final textMut = isDark ? DarkColors.textMuted   : LightColors.textMuted;
    final done = recordedRaw != null;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: done ? AppColors.emerald.withValues(alpha: 0.4) : border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32, height: 32,
            decoration: BoxDecoration(
              color: (done ? AppColors.emerald : hi).withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: done
                  ? const Icon(Icons.check_rounded, color: AppColors.emerald, size: 18)
                  : Text('$index',
                      style: TextStyle(color: hi, fontWeight: FontWeight.w800, fontSize: 13)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(color: textPri, fontWeight: FontWeight.w700, fontSize: 14)),
                const SizedBox(height: 2),
                Text(
                  done ? 'Recorded raw value: $recordedRaw' : instructions,
                  style: TextStyle(color: textMut, fontSize: 11.5, height: 1.4),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            onPressed: canRecord ? onRecord : null,
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              minimumSize: Size.zero,
            ),
            child: Text(done ? 'Update' : 'Record', style: const TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }
}

class _WarningBanner extends StatelessWidget {
  final String text;
  const _WarningBanner({required this.text});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.warning.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.warning.withValues(alpha: 0.3)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.warning_amber_rounded, color: AppColors.warning, size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Text(text,
                  style: const TextStyle(color: AppColors.warning, fontSize: 12.5, height: 1.4)),
            ),
          ],
        ),
      );
}
