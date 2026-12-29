import 'dart:math';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart' hide TextDirection;
import '../../constants/app_constants.dart';
import '../../models/telemetry_model.dart';
import '../../providers/calibration_provider.dart';
import '../../providers/telemetry_history_provider.dart';
import '../../providers/telemetry_provider.dart';
import '../../providers/theme_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/analytics_csv.dart';
import '../../utils/analytics_pdf.dart';

class AnalyticsScreen extends ConsumerWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark       = ref.watch(isDarkModeProvider);
    final historyAsync = ref.watch(telemetryHistoryProvider);
    final liveAsync    = ref.watch(telemetryProvider);
    final range        = ref.watch(timeRangeProvider);
    final todFilter    = ref.watch(timeOfDayFilterProvider);
    final hi           = isDark ? DarkColors.highlight   : LightColors.highlight;
    final textPri      = isDark ? DarkColors.textPrimary : LightColors.textPrimary;
    final textMut      = isDark ? DarkColors.textMuted   : LightColors.textMuted;

    final subtitleText = switch (range) {
      TimeRange.day   => 'Last 24 hours of sensor data',
      TimeRange.week  => 'Last 7 days of sensor data',
      TimeRange.month => 'Last 30 days of sensor data',
      TimeRange.all   => 'All recorded sensor data',
    };

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            // ── Header ────────────────────────────────────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text('Telemetry Insights',
                              style: TextStyle(
                                  fontSize: 26, fontWeight: FontWeight.w800,
                                  color: textPri, letterSpacing: -0.8)),
                        ),
                        _LiveStreamBadge(
                          isStreaming: historyAsync.hasValue,
                          hi: hi, isDark: isDark,
                        ),
                        const SizedBox(width: 10),
                        _ExportButton(isDark: isDark, hi: hi),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(subtitleText,
                        style: TextStyle(color: textMut, fontSize: 13)),
                  ],
                ),
              ),
            ),

            // ── Time range filter ─────────────────────────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
                child: _TimeRangeFilter(isDark: isDark),
              ),
            ),

            // ── Time of day filter ────────────────────────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
                child: _TimeOfDayFilter(isDark: isDark),
              ),
            ),

            // ── Live environment bar ───────────────────────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                child: liveAsync.when(
                  loading: () => const SizedBox.shrink(),
                  error:   (e, s) => const SizedBox.shrink(),
                  data:    (t) => _LiveEnvBar(telemetry: t, isDark: isDark),
                ),
              ),
            ),

            // ── Charts ────────────────────────────────────────────────────
            SliverToBoxAdapter(
              child: historyAsync.when(
                loading: () => SizedBox(
                  height: 300,
                  child: Center(child: CircularProgressIndicator(color: hi)),
                ),
                error: (e, _) => Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: Text('Failed to load analytics.',
                        style: TextStyle(color: AppColors.critical)),
                  ),
                ),
                data: (history) => history.isEmpty
                    ? _EmptyState(isDark: isDark)
                    : _AnalyticsBody(
                        history: history,
                        live: liveAsync.asData?.value,
                        range: range,
                        todFilter: todFilter,
                        isDark: isDark,
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Time range filter chips ───────────────────────────────────────────────────
class _TimeRangeFilter extends ConsumerWidget {
  final bool isDark;
  const _TimeRangeFilter({required this.isDark});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(timeRangeProvider);
    final hi      = isDark ? DarkColors.highlight   : LightColors.highlight;
    final surface = isDark ? DarkColors.surface     : LightColors.surface;
    final border  = isDark ? DarkColors.border      : LightColors.border;
    final textMut = isDark ? DarkColors.textMuted   : LightColors.textMuted;

    const labels = {
      TimeRange.day:   'Today',
      TimeRange.week:  'Week',
      TimeRange.month: 'Month',
      TimeRange.all:   'All',
    };

    return Row(
      children: TimeRange.values.map((range) {
        final isSelected = selected == range;
        return Padding(
          padding: const EdgeInsets.only(right: 8),
          child: GestureDetector(
            onTap: () => ref.read(timeRangeProvider.notifier).state = range,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
              decoration: BoxDecoration(
                color:  isSelected ? hi.withValues(alpha: 0.15) : surface,
                borderRadius: BorderRadius.circular(100),
                border: Border.all(
                  color: isSelected ? hi.withValues(alpha: 0.5) : border,
                  width: isSelected ? 1.5 : 1,
                ),
              ),
              child: Text(
                labels[range]!,
                style: TextStyle(
                  color: isSelected ? hi : textMut,
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

// ── Time of day filter chips ──────────────────────────────────────────────────
class _TimeOfDayFilter extends ConsumerWidget {
  final bool isDark;
  const _TimeOfDayFilter({required this.isDark});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(timeOfDayFilterProvider);
    final hi      = isDark ? DarkColors.highlight   : LightColors.highlight;
    final surface = isDark ? DarkColors.surface     : LightColors.surface;
    final border  = isDark ? DarkColors.border      : LightColors.border;
    final textMut = isDark ? DarkColors.textMuted   : LightColors.textMuted;

    const labels = {
      TimeOfDayFilter.all:       'All Day',
      TimeOfDayFilter.morning:   'Morning',
      TimeOfDayFilter.afternoon: 'Afternoon',
      TimeOfDayFilter.evening:   'Evening',
      TimeOfDayFilter.night:     'Night',
    };
    const icons = {
      TimeOfDayFilter.all:       Icons.schedule_rounded,
      TimeOfDayFilter.morning:   Icons.wb_twilight_rounded,
      TimeOfDayFilter.afternoon: Icons.wb_sunny_rounded,
      TimeOfDayFilter.evening:   Icons.nights_stay_outlined,
      TimeOfDayFilter.night:     Icons.bedtime_rounded,
    };

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: TimeOfDayFilter.values.map((filter) {
          final isSelected = selected == filter;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () => ref.read(timeOfDayFilterProvider.notifier).state = filter,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: isSelected ? hi.withValues(alpha: 0.15) : surface,
                  borderRadius: BorderRadius.circular(100),
                  border: Border.all(
                    color: isSelected ? hi.withValues(alpha: 0.5) : border,
                    width: isSelected ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icons[filter], size: 13, color: isSelected ? hi : textMut),
                    const SizedBox(width: 5),
                    Text(
                      labels[filter]!,
                      style: TextStyle(
                        color: isSelected ? hi : textMut,
                        fontSize: 11.5,
                        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

// ── Live streaming badge (animated) ──────────────────────────────────────────
class _LiveStreamBadge extends StatefulWidget {
  final bool isStreaming;
  final Color hi;
  final bool isDark;
  const _LiveStreamBadge({required this.isStreaming, required this.hi, required this.isDark});

  @override
  State<_LiveStreamBadge> createState() => _LiveStreamBadgeState();
}

class _LiveStreamBadgeState extends State<_LiveStreamBadge>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
      ..repeat(reverse: true);
    _anim = Tween<double>(begin: 0.25, end: 1.0).animate(
        CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.isStreaming ? widget.hi : AppColors.critical;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(100),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.isStreaming)
            AnimatedBuilder(
              animation: _anim,
              builder: (_, child) => Container(
                width: 6, height: 6,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: _anim.value),
                  shape: BoxShape.circle,
                ),
              ),
            )
          else
            Container(width: 6, height: 6,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text(
            widget.isStreaming ? 'LIVE' : 'WAITING',
            style: TextStyle(color: color, fontSize: 10,
                fontWeight: FontWeight.w800, letterSpacing: 1),
          ),
        ],
      ),
    );
  }
}

// ── Export button (PDF / CSV report) ──────────────────────────────────────────
class _ExportButton extends ConsumerStatefulWidget {
  final bool isDark;
  final Color hi;
  const _ExportButton({required this.isDark, required this.hi});

  @override
  ConsumerState<_ExportButton> createState() => _ExportButtonState();
}

class _ExportButtonState extends ConsumerState<_ExportButton> {
  bool _busy = false;

  Future<void> _export(bool asCsv) async {
    final history = ref.read(telemetryHistoryProvider).value ?? [];
    final range = ref.read(timeRangeProvider);
    if (history.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No data to export yet.')),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      if (asCsv) {
        await shareAnalyticsCsv(range: range, history: history);
      } else {
        await shareAnalyticsPdf(range: range, history: history);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Export failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showOptions() {
    final isDark = widget.isDark;
    final surface = isDark ? DarkColors.surface : LightColors.surface;
    final textPri = isDark ? DarkColors.textPrimary : LightColors.textPrimary;
    final textMut = isDark ? DarkColors.textMuted : LightColors.textMuted;

    showModalBottomSheet(
      context: context,
      backgroundColor: surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Text('Export Telemetry Report',
                style: TextStyle(color: textPri, fontWeight: FontWeight.w800, fontSize: 16)),
            Text('Based on the currently selected time range',
                style: TextStyle(color: textMut, fontSize: 12)),
            ListTile(
              leading: Icon(Icons.picture_as_pdf_rounded, color: AppColors.critical),
              title: Text('Export as PDF', style: TextStyle(color: textPri, fontWeight: FontWeight.w600)),
              subtitle: Text('Summary + readings table', style: TextStyle(color: textMut, fontSize: 12)),
              onTap: () {
                Navigator.pop(sheetContext);
                _export(false);
              },
            ),
            ListTile(
              leading: Icon(Icons.table_chart_rounded, color: AppColors.emerald),
              title: Text('Export as CSV', style: TextStyle(color: textPri, fontWeight: FontWeight.w600)),
              subtitle: Text('Raw sensor data for spreadsheets', style: TextStyle(color: textMut, fontSize: 12)),
              onTap: () {
                Navigator.pop(sheetContext);
                _export(true);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(100),
        onTap: _busy ? null : _showOptions,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: widget.hi.withValues(alpha: 0.1),
            shape: BoxShape.circle,
            border: Border.all(color: widget.hi.withValues(alpha: 0.3)),
          ),
          child: _busy
              ? SizedBox(
                  width: 16, height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: widget.hi),
                )
              : Icon(Icons.ios_share_rounded, size: 16, color: widget.hi),
        ),
      ),
    );
  }
}

// ── Live environment bar ──────────────────────────────────────────────────────
class _LiveEnvBar extends StatelessWidget {
  final TelemetryModel telemetry;
  final bool isDark;
  const _LiveEnvBar({required this.telemetry, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final elevated = isDark ? DarkColors.surfaceElevated : LightColors.surfaceElevated;
    final border   = isDark ? DarkColors.border          : LightColors.border;
    final textPri  = isDark ? DarkColors.textPrimary     : LightColors.textPrimary;
    final textMut  = isDark ? DarkColors.textMuted       : LightColors.textMuted;
    final hi       = isDark ? DarkColors.highlight       : LightColors.highlight;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: elevated,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          _EnvTile(icon: Icons.thermostat_rounded, color: AppColors.warning,
              value: '${telemetry.tempC.toStringAsFixed(1)}°C', label: 'Temperature',
              textPri: textPri, textMut: textMut),
          _Divider(isDark: isDark),
          _EnvTile(icon: Icons.water_drop_rounded, color: AppColors.water,
              value: '${telemetry.humidityPct.toStringAsFixed(0)}%', label: 'Humidity',
              textPri: textPri, textMut: textMut),
          _Divider(isDark: isDark),
          _EnvTile(icon: Icons.eco_rounded, color: hi,
              value: '${telemetry.soil1Pct.toStringAsFixed(0)}%', label: 'Soil',
              textPri: textPri, textMut: textMut),
          _Divider(isDark: isDark),
          _EnvTile(icon: Icons.speed_rounded, color: AppColors.emerald,
              value: '${telemetry.flow1Lpm.toStringAsFixed(1)}L/m', label: 'Flow',
              textPri: textPri, textMut: textMut),
          _Divider(isDark: isDark),
          _EnvTile(icon: Icons.water_rounded, color: AppColors.cyan,
              value: telemetry.tankLevelPct != null
                  ? '${telemetry.tankLevelPct!.toStringAsFixed(0)}%' : '—',
              label: 'Tank',
              textPri: textPri, textMut: textMut),
        ],
      ),
    );
  }
}

class _EnvTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String value, label;
  final Color textPri, textMut;
  const _EnvTile({required this.icon, required this.color, required this.value,
      required this.label, required this.textPri, required this.textMut});

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(
          children: [
            Icon(icon, color: color, size: 16),
            const SizedBox(height: 4),
            Text(value, style: TextStyle(color: textPri, fontWeight: FontWeight.w800, fontSize: 13)),
            Text(label, style: TextStyle(color: textMut, fontSize: 9), textAlign: TextAlign.center),
          ],
        ),
      );
}

class _Divider extends StatelessWidget {
  final bool isDark;
  const _Divider({required this.isDark});

  @override
  Widget build(BuildContext context) => Container(
      width: 1, height: 32,
      color: (isDark ? DarkColors.border : LightColors.border));
}

// ── Empty state ───────────────────────────────────────────────────────────────
class _EmptyState extends StatelessWidget {
  final bool isDark;
  const _EmptyState({required this.isDark});

  @override
  Widget build(BuildContext context) {
    final textMut = isDark ? DarkColors.textMuted : LightColors.textMuted;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 80, horizontal: 48),
      child: Column(
        children: [
          SvgPicture.asset('assets/images/empty_chart.svg', width: 120, height: 120),
          const SizedBox(height: 16),
          Text('No history yet',
              style: TextStyle(color: textMut, fontWeight: FontWeight.w600, fontSize: 16)),
          const SizedBox(height: 6),
          Text('Data will stream here as the system runs.',
              textAlign: TextAlign.center,
              style: TextStyle(color: textMut.withValues(alpha: 0.6), fontSize: 13)),
        ],
      ),
    );
  }
}

// ── Analytics body ────────────────────────────────────────────────────────────
class _AnalyticsBody extends ConsumerWidget {
  final List<TelemetryModel> history;
  final TelemetryModel? live;
  final TimeRange range;
  final TimeOfDayFilter todFilter;
  final bool isDark;
  const _AnalyticsBody({
    required this.history, this.live, required this.range,
    required this.todFilter, required this.isDark,
  });

  double _avg(List<double> d) => d.isEmpty ? 0 : d.reduce((a, b) => a + b) / d.length;
  double _maxOf(List<double> d) => d.isEmpty ? 0 : d.reduce(max);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textPri = isDark ? DarkColors.textPrimary : LightColors.textPrimary;
    final textMut = isDark ? DarkColors.textMuted   : LightColors.textMuted;
    final surface = isDark ? DarkColors.surface     : LightColors.surface;
    final track   = isDark ? DarkColors.surfaceElevated : LightColors.border;
    final hi      = isDark ? DarkColors.highlight   : LightColors.highlight;

    // Merge live telemetry as the trailing data point so charts always show
    // the current sensor values even when the history snapshot is stale.
    final List<TelemetryModel> data = (live != null &&
            live!.timestamp > 0 &&
            live!.timestamp > (history.isEmpty ? 0 : history.last.timestamp) + 5000)
        ? [...history, live!]
        : history;

    final soil1    = data.map((e) => e.soil1Pct).toList();
    // TelemetryModel already clamps to the YF-S401's 0–6 L/min range.
    final flow1    = data.map((e) => e.flow1Lpm).toList();
    final temp     = data.map((e) => e.tempC).toList();
    final humidity = data.map((e) => e.humidityPct).toList();
    final tank     = data.map((e) => e.tankLevelPct ?? 0.0).toList();

    final avgSoil1 = _avg(soil1);
    final avgFlow  = _avg(flow1);

    final bucketed = _bucketData(data, range, todFilter);
    final hasFilteredData = bucketed.xLabels.isNotEmpty;

    final tankCapacity = ref.watch(calibrationProvider).value?.tank.capacityLiters ?? 0.0;
    final latestTankLiters = data.isNotEmpty ? data.last.tankLevelLiters : null;

    final waterUsedSubtitle = switch (range) {
      TimeRange.day   => 'Liters delivered per hour',
      TimeRange.week  => 'Liters delivered per day',
      TimeRange.month => 'Liters delivered per day',
      TimeRange.all   => 'Liters delivered per reading',
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 120),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Stat chips ────────────────────────────────────────────────
          Row(
            children: [
              _StatChip(label: 'Soil Avg', value: '${avgSoil1.toStringAsFixed(1)}%',
                  color: hi, isDark: isDark),
              const SizedBox(width: 10),
              _StatChip(label: 'Avg Flow', value: '${avgFlow.toStringAsFixed(2)}L/m',
                  color: AppColors.water, isDark: isDark),
              const SizedBox(width: 10),
              _StatChip(label: 'Readings', value: '${history.length}',
                  color: AppColors.emerald, isDark: isDark),
            ],
          ),
          const SizedBox(height: 24),

          if (!hasFilteredData)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Row(
                children: [
                  Icon(Icons.nights_stay_outlined, color: textMut, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'No readings during this time of day for the selected range.',
                      style: TextStyle(color: textMut, fontSize: 12.5, height: 1.4),
                    ),
                  ),
                ],
              ),
            )
          else ...[
            // ── Soil moisture chart ─────────────────────────────────────
            _ChartCard(
              title: 'Soil Moisture', subtitle: 'Zone 1',
              series1: bucketed.soil1, series2: const [],
              color1: hi, color2: Colors.transparent,
              label1: 'Zone 1', label2: '',
              maxY: 100, unit: '%',
              xLabels: bucketed.xLabels,
              surface: surface, track: track, isDark: isDark,
              textPri: textPri, textMut: textMut,
            ),
            const SizedBox(height: 20),

            // ── Flow rate chart ─────────────────────────────────────────
            _ChartCard(
              title: 'Flow Rate',
              subtitle: flow1.any((v) => v > 0.1) ? 'Pump 1 — peak per bucket' : 'Pump 1 — no flow recorded yet',
              series1: bucketed.flow1, series2: const [],
              color1: AppColors.warning, color2: Colors.transparent,
              label1: 'Peak Flow L/m', label2: '',
              // Low-flow rigs (~0.3-0.5 L/min) look like a flat line against the
              // YF-S401's full 6 L/min range, so zoom the axis to the data: 1.5x
              // the observed peak, floored at 1.0 and capped at the sensor max.
              maxY: (_maxOf(bucketed.flow1) * 1.5).clamp(1.0, AppConstants.kFlowMaxLpm),
              unit: 'L/m',
              xLabels: bucketed.xLabels,
              surface: surface, track: track, isDark: isDark,
              textPri: textPri, textMut: textMut,
            ),
            const SizedBox(height: 20),

            // ── Water used bar chart ─────────────────────────────────────
            _BarChartCard(
              title: 'Water Used', subtitle: waterUsedSubtitle,
              series: bucketed.waterUsed, xLabels: bucketed.waterUsedLabels,
              color: AppColors.emerald, unit: 'L',
              surface: surface, track: track, isDark: isDark,
              textPri: textPri, textMut: textMut,
            ),
            const SizedBox(height: 20),

            // ── Temperature chart ────────────────────────────────────────
            if (temp.any((t) => t > 0)) ...[
              _ChartCard(
                title: 'Temperature', subtitle: 'DHT22 Sensor',
                series1: bucketed.temp, series2: const [],
                color1: AppColors.warning, color2: Colors.transparent,
                label1: 'Temp °C', label2: '',
                maxY: _maxOf(bucketed.temp) < 5 ? 40 : _maxOf(bucketed.temp) * 1.2,
                unit: '°C',
                xLabels: bucketed.xLabels,
                surface: surface, track: track, isDark: isDark,
                textPri: textPri, textMut: textMut,
              ),
              const SizedBox(height: 20),
            ],

            // ── Air humidity chart ───────────────────────────────────────
            if (humidity.any((h) => h > 0)) ...[
              _ChartCard(
                title: 'Air Humidity', subtitle: 'DHT22 Sensor',
                series1: bucketed.humidity, series2: const [],
                color1: AppColors.water, color2: Colors.transparent,
                label1: 'Humidity %', label2: '',
                maxY: 100,
                unit: '%',
                xLabels: bucketed.xLabels,
                surface: surface, track: track, isDark: isDark,
                textPri: textPri, textMut: textMut,
              ),
              const SizedBox(height: 20),
            ],

            // ── Water tank level chart ────────────────────────────────────
            if (tank.any((v) => v > 0)) ...[
              _ChartCard(
                title: 'Water Tank Level', subtitle: 'Resistive Level Sensor',
                series1: bucketed.tank, series2: const [],
                color1: AppColors.cyan, color2: Colors.transparent,
                label1: 'Tank %', label2: '',
                maxY: 100, unit: '%',
                xLabels: bucketed.xLabels,
                surface: surface, track: track, isDark: isDark,
                textPri: textPri, textMut: textMut,
              ),
              if (tankCapacity > 0 && latestTankLiters != null) ...[
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Row(
                    children: [
                      Icon(Icons.water_rounded, color: AppColors.cyan, size: 14),
                      const SizedBox(width: 6),
                      Text(
                        '${latestTankLiters.toStringAsFixed(1)} L / ${tankCapacity.toStringAsFixed(1)} L capacity',
                        style: TextStyle(color: textMut, fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ],
        ],
      ),
    );
  }
}

// ── Chart bucketing ──────────────────────────────────────────────────────────
// Groups raw telemetry samples into a fixed series of time buckets so charts
// show values spread across the whole period (not just the first/last point),
// with x-axis labels at sensible intervals.
class _BucketResult {
  final List<String?> xLabels;
  final List<double> soil1, flow1, temp, humidity, tank, waterUsed;
  final List<String?> waterUsedLabels;
  const _BucketResult({
    required this.xLabels,
    required this.soil1,
    required this.flow1,
    required this.temp,
    required this.humidity,
    required this.tank,
    required this.waterUsed,
    required this.waterUsedLabels,
  });
}

/// Whether [dt]'s local hour falls inside the given time-of-day band.
bool _inTimeOfDay(DateTime dt, TimeOfDayFilter filter) {
  final h = dt.hour;
  switch (filter) {
    case TimeOfDayFilter.all:       return true;
    case TimeOfDayFilter.morning:   return h >= 6 && h < 12;
    case TimeOfDayFilter.afternoon: return h >= 12 && h < 18;
    case TimeOfDayFilter.evening:   return h >= 18 && h < 24;
    case TimeOfDayFilter.night:     return h < 6;
  }
}

_BucketResult _bucketData(List<TelemetryModel> data, TimeRange range, TimeOfDayFilter todFilter) {
  final filtered = todFilter == TimeOfDayFilter.all
      ? data
      : data.where((e) => _inTimeOfDay(DateTime.fromMillisecondsSinceEpoch(e.timestamp), todFilter)).toList();

  if (filtered.isEmpty) {
    return const _BucketResult(
      xLabels: [], soil1: [], flow1: [], temp: [], humidity: [], tank: [],
      waterUsed: [], waterUsedLabels: [],
    );
  }

  // Liters delivered since the previous sample (flow rate × elapsed minutes),
  // used to build the "Water Used" bar chart. Capped at a 15-minute gap so a
  // sensor outage (or a gap introduced by the time-of-day filter) doesn't
  // register as a huge spurious volume.
  final increments = List<double>.filled(filtered.length, 0.0);
  for (int i = 1; i < filtered.length; i++) {
    final dtMin = (filtered[i].timestamp - filtered[i - 1].timestamp) / 60000.0;
    if (dtMin > 0 && dtMin <= 15) {
      increments[i] = filtered[i].flow1Lpm * dtMin;
    }
  }

  // "All" isn't calendar-aligned — show the raw series with start/end labels,
  // same as the previous behaviour.
  if (range == TimeRange.all) {
    final n = filtered.length;
    final labels = List<String?>.filled(n, null);
    labels[0] = DateFormat('MMM d').format(DateTime.fromMillisecondsSinceEpoch(filtered.first.timestamp));
    if (n > 1) labels[n - 1] = DateFormat('MMM d').format(DateTime.fromMillisecondsSinceEpoch(filtered.last.timestamp));
    return _BucketResult(
      xLabels: labels,
      soil1: filtered.map((e) => e.soil1Pct).toList(),
      flow1: filtered.map((e) => e.flow1Lpm).toList(),
      temp: filtered.map((e) => e.tempC).toList(),
      humidity: filtered.map((e) => e.humidityPct).toList(),
      tank: filtered.map((e) => e.tankLevelPct ?? 0.0).toList(),
      waterUsed: increments,
      waterUsedLabels: labels,
    );
  }

  final now = DateTime.now();
  final int periodCount;
  final int Function(DateTime dt) periodIndexFn;
  final List<String?> xLabels;

  switch (range) {
    case TimeRange.day:
      // Buckets = each hour of "today" up to and including the current hour.
      periodCount = now.hour + 1;
      periodIndexFn = (dt) => dt.hour;
      xLabels = List<String?>.generate(
          periodCount, (i) => i % 4 == 0 ? '${i.toString().padLeft(2, '0')}:00' : null);
      break;
    case TimeRange.week:
      // Buckets = each day from this week's Monday up to today.
      periodCount = now.weekday; // 1 (Mon) .. 7 (Sun)
      final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));
      periodIndexFn = (dt) => dt.weekday - 1;
      xLabels = List<String?>.generate(
          periodCount, (i) => DateFormat('EEE').format(monday.add(Duration(days: i))));
      break;
    case TimeRange.month:
      // Buckets = each day from the 1st of this month up to today.
      periodCount = now.day;
      periodIndexFn = (dt) => dt.day - 1;
      const labelStep = 5;
      xLabels = List<String?>.generate(
          periodCount, (i) => (i == 0 || (i + 1) % labelStep == 0) ? '${i + 1}' : null);
      break;
    case TimeRange.all:
      throw StateError('handled above');
  }

  List<double> bucket(double Function(TelemetryModel) selector) {
    final sums = List<double>.filled(periodCount, 0.0);
    final counts = List<int>.filled(periodCount, 0);
    for (final item in filtered) {
      final idx = periodIndexFn(DateTime.fromMillisecondsSinceEpoch(item.timestamp));
      if (idx < 0 || idx >= periodCount) continue;
      sums[idx] += selector(item);
      counts[idx]++;
    }

    final values = List<double>.filled(periodCount, 0.0);
    double lastKnown = 0.0;
    bool haveAny = false;
    for (int i = 0; i < periodCount; i++) {
      if (counts[i] > 0) {
        values[i] = sums[i] / counts[i];
        lastKnown = values[i];
        haveAny = true;
      } else {
        // Carry the last known value forward so gaps don't drop to zero.
        values[i] = haveAny ? lastKnown : 0.0;
      }
    }
    return values;
  }

  // Sum (not average) of per-sample water increments per bucket — an empty
  // bucket means "no water delivered", so it stays at 0 (no carry-forward).
  List<double> bucketSum(List<double> values) {
    final sums = List<double>.filled(periodCount, 0.0);
    for (int i = 0; i < filtered.length; i++) {
      final idx = periodIndexFn(DateTime.fromMillisecondsSinceEpoch(filtered[i].timestamp));
      if (idx < 0 || idx >= periodCount) continue;
      sums[idx] += values[i];
    }
    return sums;
  }

  // Peak (not average) value per bucket — a watering session usually only
  // covers a few minutes of an hour/day-wide bucket, so averaging dilutes a
  // 0.5-0.6 L/min burst down toward 0. Taking the max instead reflects the
  // actual flow rate seen during that bucket, matching the dashboard's live
  // reading. Empty buckets stay 0 (no carry-forward).
  List<double> bucketMax(double Function(TelemetryModel) selector) {
    final maxes = List<double>.filled(periodCount, 0.0);
    for (final item in filtered) {
      final idx = periodIndexFn(DateTime.fromMillisecondsSinceEpoch(item.timestamp));
      if (idx < 0 || idx >= periodCount) continue;
      final v = selector(item);
      if (v > maxes[idx]) maxes[idx] = v;
    }
    return maxes;
  }

  return _BucketResult(
    xLabels: xLabels,
    soil1: bucket((e) => e.soil1Pct),
    flow1: bucketMax((e) => e.flow1Lpm),
    temp: bucket((e) => e.tempC),
    humidity: bucket((e) => e.humidityPct),
    tank: bucket((e) => e.tankLevelPct ?? 0.0),
    waterUsed: bucketSum(increments),
    waterUsedLabels: xLabels,
  );
}

class _StatChip extends StatelessWidget {
  final String label, value;
  final Color color;
  final bool isDark;
  const _StatChip({required this.label, required this.value, required this.color, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final surface = isDark ? DarkColors.surface : LightColors.surface;
    final textMut = isDark ? DarkColors.textMuted : LightColors.textMuted;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value, style: TextStyle(color: color, fontSize: 18,
                fontWeight: FontWeight.w900, letterSpacing: -0.5)),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(color: textMut, fontSize: 10, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

class _ChartCard extends StatelessWidget {
  final String title, subtitle, label1, label2, unit;
  final List<String?> xLabels;
  final List<double> series1, series2;
  final Color color1, color2;
  final double maxY;
  final Color surface, track, textPri, textMut;
  final bool isDark;

  const _ChartCard({
    required this.title, required this.subtitle,
    required this.series1, required this.series2,
    required this.color1, required this.color2,
    required this.label1, required this.label2,
    required this.maxY, required this.unit,
    required this.xLabels,
    required this.surface, required this.track, required this.isDark,
    required this.textPri, required this.textMut,
  });

  static String _fmt(double v) => v >= 10 ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  LineChartBarData _seriesData(List<double> values, Color color) {
    return LineChartBarData(
      spots: List.generate(values.length, (i) => FlSpot(i.toDouble(), values[i])),
      isCurved: true,
      curveSmoothness: 0.3,
      color: color,
      barWidth: 2.5,
      dotData: FlDotData(
        show: true,
        checkToShowDot: (spot, bar) => bar.spots.isNotEmpty && spot.x == bar.spots.last.x,
        getDotPainter: (spot, percent, bar, index) => FlDotCirclePainter(
          radius: 4,
          color: color,
          strokeWidth: 2,
          strokeColor: Colors.white.withValues(alpha: 0.85),
        ),
      ),
      belowBarData: BarAreaData(
        show: true,
        gradient: LinearGradient(
          begin: Alignment.topCenter, end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.18), color.withValues(alpha: 0.0)],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final n = series1.isNotEmpty ? series1.length : series2.length;
    final maxX = n > 1 ? (n - 1).toDouble() : 1.0;
    final yInterval = maxY > 0 ? maxY / 4 : 1.0;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(32),
        boxShadow: isDark
            ? []
            : [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 20, offset: const Offset(0, 8))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,    style: TextStyle(color: textPri, fontSize: 18, fontWeight: FontWeight.bold)),
                  Text('$subtitle  ·  $unit', style: TextStyle(color: textMut, fontSize: 12)),
                ],
              ),
              const Spacer(),
              if (label1.isNotEmpty) _LegendDot(color: color1, label: label1, textMut: textMut),
              if (label2.isNotEmpty && series2.isNotEmpty) ...[
                const SizedBox(width: 14),
                _LegendDot(color: color2, label: label2, textMut: textMut),
              ],
            ],
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 176, width: double.infinity,
            child: (series1.isEmpty && series2.isEmpty)
                ? const SizedBox.shrink()
                : LineChart(
                    LineChartData(
                      minX: 0, maxX: maxX,
                      minY: 0, maxY: maxY,
                      gridData: FlGridData(
                        show: true,
                        drawVerticalLine: false,
                        horizontalInterval: yInterval,
                        getDrawingHorizontalLine: (_) => FlLine(color: track, strokeWidth: 0.5),
                      ),
                      borderData: FlBorderData(show: false),
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 32,
                            interval: yInterval,
                            getTitlesWidget: (value, meta) => Text(
                              _fmt(value),
                              style: TextStyle(color: textMut.withValues(alpha: 0.55), fontSize: 8.5, fontWeight: FontWeight.w500),
                            ),
                          ),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 20,
                            interval: 1,
                            getTitlesWidget: (value, meta) {
                              final i = value.round();
                              if (i < 0 || i >= xLabels.length) return const SizedBox.shrink();
                              final label = xLabels[i];
                              if (label == null) return const SizedBox.shrink();
                              return Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(label,
                                    style: TextStyle(color: textMut.withValues(alpha: 0.55), fontSize: 8.5, fontWeight: FontWeight.w500)),
                              );
                            },
                          ),
                        ),
                      ),
                      lineTouchData: LineTouchData(
                        touchTooltipData: LineTouchTooltipData(
                          getTooltipColor: (_) => isDark ? DarkColors.surfaceElevated : LightColors.surfaceElevated,
                          getTooltipItems: (touchedSpots) => touchedSpots.map((spot) {
                            return LineTooltipItem(
                              '${_fmt(spot.y)} $unit',
                              TextStyle(color: spot.bar.color ?? textPri, fontSize: 11, fontWeight: FontWeight.w800),
                            );
                          }).toList(),
                        ),
                      ),
                      lineBarsData: [
                        if (series2.isNotEmpty) _seriesData(series2, color2),
                        if (series1.isNotEmpty) _seriesData(series1, color1),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  final Color textMut;
  const _LegendDot({required this.color, required this.label, required this.textMut});

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 5),
          Text(label, style: TextStyle(color: textMut, fontSize: 11, fontWeight: FontWeight.w600)),
        ],
      );
}

// ── Water Used bar chart card ─────────────────────────────────────────────────
class _BarChartCard extends StatelessWidget {
  final String title, subtitle, unit;
  final List<double> series;
  final List<String?> xLabels;
  final Color color;
  final Color surface, track, textPri, textMut;
  final bool isDark;

  const _BarChartCard({
    required this.title, required this.subtitle, required this.unit,
    required this.series, required this.xLabels, required this.color,
    required this.surface, required this.track, required this.isDark,
    required this.textPri, required this.textMut,
  });

  static String _fmt(double v) => v >= 10 ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final dataMax = series.isEmpty ? 0.0 : series.reduce(max);
    final maxY = dataMax <= 0 ? 1.0 : dataMax * 1.2;
    final yInterval = maxY / 4;
    final barWidth = series.length <= 8 ? 18.0 : (series.length <= 24 ? 8.0 : 3.0);

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(32),
        boxShadow: isDark
            ? []
            : [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 20, offset: const Offset(0, 8))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,    style: TextStyle(color: textPri, fontSize: 18, fontWeight: FontWeight.bold)),
                  Text('$subtitle  ·  $unit', style: TextStyle(color: textMut, fontSize: 12)),
                ],
              ),
              const Spacer(),
              _LegendDot(color: color, label: title, textMut: textMut),
            ],
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 176, width: double.infinity,
            child: series.isEmpty
                ? const SizedBox.shrink()
                : BarChart(
                    BarChartData(
                      minY: 0, maxY: maxY,
                      alignment: BarChartAlignment.spaceBetween,
                      gridData: FlGridData(
                        show: true,
                        drawVerticalLine: false,
                        horizontalInterval: yInterval,
                        getDrawingHorizontalLine: (_) => FlLine(color: track, strokeWidth: 0.5),
                      ),
                      borderData: FlBorderData(show: false),
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 32,
                            interval: yInterval,
                            getTitlesWidget: (value, meta) => Text(
                              _fmt(value),
                              style: TextStyle(color: textMut.withValues(alpha: 0.55), fontSize: 8.5, fontWeight: FontWeight.w500),
                            ),
                          ),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 20,
                            interval: 1,
                            getTitlesWidget: (value, meta) {
                              final i = value.toInt();
                              if (i < 0 || i >= xLabels.length) return const SizedBox.shrink();
                              final label = xLabels[i];
                              if (label == null) return const SizedBox.shrink();
                              return Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(label,
                                    style: TextStyle(color: textMut.withValues(alpha: 0.55), fontSize: 8.5, fontWeight: FontWeight.w500)),
                              );
                            },
                          ),
                        ),
                      ),
                      barTouchData: BarTouchData(
                        touchTooltipData: BarTouchTooltipData(
                          getTooltipColor: (_) => isDark ? DarkColors.surfaceElevated : LightColors.surfaceElevated,
                          getTooltipItem: (group, groupIndex, rod, rodIndex) => BarTooltipItem(
                            '${rod.toY.toStringAsFixed(2)} $unit',
                            TextStyle(color: textPri, fontSize: 11, fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                      barGroups: List.generate(series.length, (i) => BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: series[i],
                            color: color,
                            width: barWidth,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ],
                      )),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
