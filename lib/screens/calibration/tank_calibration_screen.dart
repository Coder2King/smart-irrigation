import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/calibration_model.dart';
import '../../providers/calibration_provider.dart';
import '../../providers/telemetry_provider.dart';
import '../../providers/theme_provider.dart';
import '../../theme/app_theme.dart';

/// Step-by-step wizard: pour water into the tank in even steps (using a
/// measuring container as reference), recording the live raw ADC reading
/// from the resistive level sensor at each step. Saves a piecewise-linear
/// raw -> litres mapping to `users/{uid}/config/calibration/tank`, which the
/// gateway firmware polls and applies — no reflash needed.
class TankCalibrationScreen extends ConsumerStatefulWidget {
  const TankCalibrationScreen({super.key});

  @override
  ConsumerState<TankCalibrationScreen> createState() => _TankCalibrationScreenState();
}

class _TankCalibrationScreenState extends ConsumerState<TankCalibrationScreen> {
  static const _stepCount = 6;

  final _capacityCtrl = TextEditingController(text: '3.0');
  List<double> _stepLiters = [];
  final Map<double, int> _recorded = {};
  bool _saving = false;
  bool _loadedExisting = false;

  @override
  void initState() {
    super.initState();
    _generateSteps();
  }

  @override
  void dispose() {
    _capacityCtrl.dispose();
    super.dispose();
  }

  void _generateSteps() {
    final capacity = double.tryParse(_capacityCtrl.text.trim()) ?? 3.0;
    final stepSize = capacity / _stepCount;
    setState(() {
      _stepLiters = List.generate(
        _stepCount + 1,
        (i) => double.parse((i * stepSize).toStringAsFixed(2)),
      );
      _recorded.clear();
    });
  }

  void _loadExisting(TankCalibration cal) {
    if (_loadedExisting || !cal.isCalibrated) return;
    _loadedExisting = true;

    _capacityCtrl.text = cal.capacityLiters.toStringAsFixed(2);
    _generateSteps();

    for (final point in cal.points) {
      for (final step in _stepLiters) {
        if ((point.liters - step).abs() < 0.05) {
          _recorded[step] = point.raw;
          break;
        }
      }
    }
    setState(() {});
  }

  void _recordPoint(double liters) {
    final raw = ref.read(telemetryProvider).value?.tankRaw;
    if (raw == null) return;
    setState(() => _recorded[liters] = raw);
  }

  Future<void> _save() async {
    final capacity = double.tryParse(_capacityCtrl.text.trim()) ?? 0;
    if (capacity <= 0) {
      _showSnack('Enter a valid container capacity.', isError: true);
      return;
    }
    if (_recorded.length < 2) {
      _showSnack('Record at least 2 points before saving.', isError: true);
      return;
    }

    final points = _recorded.entries
        .map((e) => TankCalibrationPoint(raw: e.value, liters: e.key))
        .toList()
      ..sort((a, b) => a.raw.compareTo(b.raw));

    setState(() => _saving = true);
    try {
      await ref.read(calibrationNotifierProvider.notifier).saveTankCalibration(
            TankCalibration(points: points, capacityLiters: capacity),
          );
      if (mounted) _showSnack('Tank calibration saved!');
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
      final cal = next.value?.tank;
      if (cal != null) _loadExisting(cal);
    });

    final tankRaw = ref.watch(telemetryProvider).value?.tankRaw;

    final surface  = isDark ? DarkColors.surface         : LightColors.surface;
    final border   = isDark ? DarkColors.border          : LightColors.border;
    final elevated = isDark ? DarkColors.surfaceElevated : LightColors.surfaceElevated;
    final textPri  = isDark ? DarkColors.textPrimary     : LightColors.textPrimary;
    final textMut  = isDark ? DarkColors.textMuted       : LightColors.textMuted;
    final hi       = isDark ? DarkColors.highlight       : LightColors.highlight;

    return Scaffold(
      backgroundColor: isDark ? DarkColors.background : LightColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text('Tank Calibration',
            style: TextStyle(color: textPri, fontWeight: FontWeight.w700, fontSize: 17)),
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(Icons.refresh_rounded, color: textMut),
            tooltip: 'Start over',
            onPressed: _generateSteps,
          ),
        ],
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
                    Icon(Icons.science_outlined, color: hi, size: 20),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Use a measuring container as your reference. Pour water '
                        'into the tank in even steps and record the live sensor '
                        'reading at each level. More points recorded means a '
                        'more accurate level reading.',
                        style: TextStyle(color: textPri, fontSize: 12.5, height: 1.5),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              if (tankRaw == null)
                _WarningBanner(
                  text: 'Raw tank sensor data is unavailable. Reflash the ESP32 '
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
                      const Icon(Icons.sensors_rounded, color: AppColors.water, size: 20),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Live raw sensor value',
                                style: TextStyle(color: textMut, fontSize: 11, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 2),
                            Text('$tankRaw',
                                style: TextStyle(color: textPri, fontSize: 18, fontWeight: FontWeight.w800)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 20),

              Text('CONTAINER CAPACITY (LITRES)',
                  style: TextStyle(color: textMut, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: elevated,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: border),
                      ),
                      child: TextField(
                        controller: _capacityCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        style: TextStyle(color: textPri, fontSize: 14),
                        decoration: InputDecoration(
                          hintText: 'e.g. 3.0',
                          hintStyle: TextStyle(color: textMut.withValues(alpha: 0.5)),
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton(
                    onPressed: _generateSteps,
                    child: const Text('Apply'),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              Text('CALIBRATION POINTS',
                  style: TextStyle(color: textMut, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
              const SizedBox(height: 12),

              for (var i = 0; i < _stepLiters.length; i++) ...[
                _StepTile(
                  index: i,
                  liters: _stepLiters[i],
                  recordedRaw: _recorded[_stepLiters[i]],
                  canRecord: tankRaw != null,
                  isDark: isDark,
                  hi: hi,
                  onRecord: () => _recordPoint(_stepLiters[i]),
                ),
                if (i != _stepLiters.length - 1) const SizedBox(height: 10),
              ],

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

class _StepTile extends StatelessWidget {
  final int index;
  final double liters;
  final int? recordedRaw;
  final bool canRecord;
  final bool isDark;
  final Color hi;
  final VoidCallback onRecord;

  const _StepTile({
    required this.index,
    required this.liters,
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
                  : Text('${index + 1}',
                      style: TextStyle(color: hi, fontWeight: FontWeight.w800, fontSize: 13)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${liters.toStringAsFixed(2)} L',
                    style: TextStyle(color: textPri, fontWeight: FontWeight.w700, fontSize: 14)),
                const SizedBox(height: 2),
                Text(
                  done
                      ? 'Recorded raw value: $recordedRaw'
                      : (liters == 0
                          ? 'With the tank empty, tap Record'
                          : 'Fill to this level, then tap Record'),
                  style: TextStyle(color: textMut, fontSize: 11.5),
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
