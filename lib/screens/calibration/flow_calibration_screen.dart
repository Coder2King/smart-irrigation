import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../constants/app_constants.dart';
import '../../models/calibration_model.dart';
import '../../models/telemetry_model.dart';
import '../../providers/calibration_provider.dart';
import '../../providers/command_provider.dart';
import '../../providers/telemetry_provider.dart';
import '../../providers/theme_provider.dart';
import '../../theme/app_theme.dart';

/// Wizard that runs the pump for a measured period, integrating live
/// flow-rate readings against the *current* pulses/litre calibration to get
/// a volume estimate, then asks the user how many litres they actually
/// collected. The ratio of the two gives a corrected pulses/litre value —
/// no firmware reflash or raw pulse data needed.
class FlowCalibrationScreen extends ConsumerStatefulWidget {
  const FlowCalibrationScreen({super.key});

  @override
  ConsumerState<FlowCalibrationScreen> createState() => _FlowCalibrationScreenState();
}

class _FlowCalibrationScreenState extends ConsumerState<FlowCalibrationScreen> {
  bool _running = false;
  bool _saving = false;
  DateTime? _startedAt;
  int? _lastTimestamp;
  double _accumulatedLiters = 0;
  double _liveFlowLpm = 0;

  final _measuredCtrl = TextEditingController();

  @override
  void dispose() {
    _measuredCtrl.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() {
      _running = true;
      _startedAt = DateTime.now();
      _lastTimestamp = null;
      _accumulatedLiters = 0;
      _liveFlowLpm = 0;
    });
    await ref.read(commandProvider.notifier).setPump(1, true);
  }

  Future<void> _stop() async {
    await ref.read(commandProvider.notifier).setPump(1, false);
    setState(() => _running = false);

    if (_accumulatedLiters <= 0) {
      _showSnack('No flow was recorded — try running the pump for longer.', isError: true);
      return;
    }
    _showResultSheet();
  }

  void _onTelemetry(TelemetryModel t) {
    if (!_running) return;
    setState(() {
      _liveFlowLpm = t.flow1Lpm;
      if (_lastTimestamp != null && t.timestamp > _lastTimestamp!) {
        final dtMin = (t.timestamp - _lastTimestamp!) / 60000.0;
        _accumulatedLiters += t.flow1Lpm * dtMin;
      }
      _lastTimestamp = t.timestamp;
    });
  }

  double get _currentPulsesPerLitre {
    final flow1 = ref.read(calibrationProvider).value?.flow1;
    return (flow1 != null && flow1.isCalibrated)
        ? flow1.pulsesPerLitre
        : AppConstants.kDefaultFlowPulsesPerLitre;
  }

  Future<void> _computeAndSave() async {
    final measured = double.tryParse(_measuredCtrl.text.trim());
    if (measured == null || measured <= 0) {
      _showSnack('Enter a valid measured volume.', isError: true);
      return;
    }

    final newPpl = _currentPulsesPerLitre * _accumulatedLiters / measured;

    if (newPpl < 500 || newPpl > 20000) {
      final proceed = await _confirmOutOfRange(newPpl);
      if (!proceed) return;
    }

    setState(() => _saving = true);
    try {
      await ref.read(calibrationNotifierProvider.notifier).saveFlowCalibration(
            FlowCalibration(pulsesPerLitre: newPpl),
          );
      if (mounted) {
        _showSnack('Flow calibration saved! (${newPpl.toStringAsFixed(0)} pulses/L)');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<bool> _confirmOutOfRange(double value) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Unusual result'),
        content: Text(
          'The computed value (${value.toStringAsFixed(0)} pulses/L) is outside '
          'the typical range for this sensor (500-20000). Save anyway?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save Anyway')),
        ],
      ),
    );
    return result ?? false;
  }

  void _showResultSheet() {
    final isDark   = ref.read(isDarkModeProvider);
    final elevated = isDark ? DarkColors.surfaceElevated : LightColors.surfaceElevated;
    final border   = isDark ? DarkColors.border          : LightColors.border;
    final textPri  = isDark ? DarkColors.textPrimary     : LightColors.textPrimary;
    final textMut  = isDark ? DarkColors.textMuted       : LightColors.textMuted;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: elevated,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.fromLTRB(24, 20, 24, 24 + MediaQuery.of(sheetContext).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40, height: 4,
                decoration: BoxDecoration(
                    color: textMut.withValues(alpha: 0.3), borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 20),
            Text('How much water did you collect?',
                style: TextStyle(color: textPri, fontWeight: FontWeight.w800, fontSize: 17)),
            const SizedBox(height: 8),
            Text(
              'Measure the water collected during this test, then enter the '
              'volume in litres.',
              style: TextStyle(color: textMut, fontSize: 12.5, height: 1.4),
            ),
            const SizedBox(height: 16),
            Container(
              decoration: BoxDecoration(
                color: isDark ? DarkColors.surface : LightColors.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: border),
              ),
              child: TextField(
                controller: _measuredCtrl,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: TextStyle(color: textPri, fontSize: 14),
                decoration: InputDecoration(
                  hintText: 'e.g. 3.0',
                  hintStyle: TextStyle(color: textMut.withValues(alpha: 0.5)),
                  suffixText: 'L',
                  suffixStyle: TextStyle(color: textMut, fontSize: 13),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  _computeAndSave();
                },
                child: const Text('Compute & Save', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: isError ? AppColors.critical : AppColors.emerald,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
  }

  String _formatDuration(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = ref.watch(isDarkModeProvider);

    ref.listen(telemetryProvider, (previous, next) {
      final t = next.value;
      if (t != null) _onTelemetry(t);
    });

    final autoMode    = ref.watch(autoModeProvider).value ?? false;
    final calibration = ref.watch(calibrationProvider).value;
    final isCalibrated = calibration?.flow1.isCalibrated ?? false;
    final currentPpl  = isCalibrated
        ? calibration!.flow1.pulsesPerLitre
        : AppConstants.kDefaultFlowPulsesPerLitre;

    final surface = isDark ? DarkColors.surface     : LightColors.surface;
    final border  = isDark ? DarkColors.border      : LightColors.border;
    final textPri = isDark ? DarkColors.textPrimary : LightColors.textPrimary;
    final textMut = isDark ? DarkColors.textMuted   : LightColors.textMuted;
    final hi      = isDark ? DarkColors.highlight   : LightColors.highlight;

    final elapsed = _startedAt == null ? Duration.zero : DateTime.now().difference(_startedAt!);

    return Scaffold(
      backgroundColor: isDark ? DarkColors.background : LightColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text('Flow Sensor Calibration',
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
                    Icon(Icons.water_drop_outlined, color: hi, size: 20),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Place a measuring container under the outlet, then start '
                        'the test. Let the pump run for a while, stop it, and tell '
                        'us how many litres you collected — we\'ll recalibrate the '
                        'flow sensor automatically.',
                        style: TextStyle(color: textPri, fontSize: 12.5, height: 1.5),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              if (autoMode)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: _WarningBanner(
                    text: 'Auto Mode is on — the scheduler may turn the pump off '
                        'during this test. Disable it in Settings for a clean run.',
                  ),
                ),

              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: border),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.tune_rounded, color: AppColors.water, size: 20),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Current calibration',
                              style: TextStyle(color: textMut, fontSize: 11, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 2),
                          Text(
                            isCalibrated
                                ? '${currentPpl.toStringAsFixed(0)} pulses / litre'
                                : 'Not calibrated — using default ${currentPpl.toStringAsFixed(0)} pulses/litre',
                            style: TextStyle(color: textPri, fontSize: 14, fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              if (_running) ...[
                Row(
                  children: [
                    Expanded(child: _StatTile(label: 'Elapsed', value: _formatDuration(elapsed), isDark: isDark)),
                    const SizedBox(width: 12),
                    Expanded(child: _StatTile(label: 'Live Flow', value: '${_liveFlowLpm.toStringAsFixed(2)} L/min', isDark: isDark)),
                  ],
                ),
                const SizedBox(height: 12),
                _StatTile(
                  label: 'Estimated volume so far (current calibration)',
                  value: '${_accumulatedLiters.toStringAsFixed(3)} L',
                  isDark: isDark,
                  wide: true,
                ),
                const SizedBox(height: 24),
              ],

              SizedBox(
                width: double.infinity,
                child: _running
                    ? ElevatedButton.icon(
                        onPressed: _saving ? null : _stop,
                        style: ElevatedButton.styleFrom(backgroundColor: AppColors.critical),
                        icon: const Icon(Icons.stop_rounded),
                        label: const Text('Stop Test', style: TextStyle(fontWeight: FontWeight.w700)),
                      )
                    : ElevatedButton.icon(
                        onPressed: _saving ? null : _start,
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: const Text('Start Test', style: TextStyle(fontWeight: FontWeight.w700)),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label, value;
  final bool isDark;
  final bool wide;
  const _StatTile({required this.label, required this.value, required this.isDark, this.wide = false});

  @override
  Widget build(BuildContext context) {
    final surface = isDark ? DarkColors.surface : LightColors.surface;
    final border  = isDark ? DarkColors.border  : LightColors.border;
    final textPri = isDark ? DarkColors.textPrimary : LightColors.textPrimary;
    final textMut = isDark ? DarkColors.textMuted   : LightColors.textMuted;

    return Container(
      width: wide ? double.infinity : null,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: textMut, fontSize: 11, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(value, style: TextStyle(color: textPri, fontSize: 16, fontWeight: FontWeight.w800)),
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
