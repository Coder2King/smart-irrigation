import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../constants/app_constants.dart';
import '../../models/plant_profile.dart';
import '../../models/telemetry_model.dart';
import '../../models/weather_model.dart';
import '../../providers/command_provider.dart';
import '../../providers/plant_provider.dart';
import '../../providers/telemetry_provider.dart';
import '../../providers/theme_provider.dart';
import '../../providers/weather_provider.dart';
import '../../providers/zone_provider.dart';
import '../../theme/app_theme.dart';
import 'widgets/alert_banner.dart';
import 'widgets/soil_gauge.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark         = ref.watch(isDarkModeProvider);
    final telemetryAsync = ref.watch(telemetryProvider);

    return Scaffold(
      body: telemetryAsync.when(
        loading: () => _WaitingState(isDark: isDark),
        error:   (e, _) => _ErrorState(isDark: isDark),
        data:    (t) => _DashboardBody(telemetry: t, isDark: isDark),
      ),
    );
  }
}

// ── Waiting for first data ────────────────────────────────────────────────────
class _WaitingState extends StatelessWidget {
  final bool isDark;
  const _WaitingState({required this.isDark});

  @override
  Widget build(BuildContext context) {
    final textMut = isDark ? DarkColors.textMuted : LightColors.textMuted;
    final hi      = isDark ? DarkColors.highlight : LightColors.highlight;
    final textPri = isDark ? DarkColors.textPrimary : LightColors.textPrimary;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: hi),
            const SizedBox(height: 24),
            Text('Waiting for device data',
                style: TextStyle(color: textPri, fontWeight: FontWeight.w700, fontSize: 17)),
            const SizedBox(height: 8),
            Text(
              'Ensure your ESP8266 gateway is running and paired with this account.\nData will appear automatically once the device is connected.',
              textAlign: TextAlign.center,
              style: TextStyle(color: textMut, fontSize: 13, height: 1.5),
            ),
            const SizedBox(height: 20),
            TextButton.icon(
              onPressed: () => context.go('/settings'),
              icon: Icon(Icons.tune_rounded, size: 16, color: hi),
              label: Text('Open Settings', style: TextStyle(color: hi, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      ),
    );
  }
}

// ── No-data state ─────────────────────────────────────────────────────────────
class _ErrorState extends StatelessWidget {
  final bool isDark;
  const _ErrorState({required this.isDark});

  @override
  Widget build(BuildContext context) {
    final textMut = isDark ? DarkColors.textMuted : LightColors.textMuted;
    final hi      = isDark ? DarkColors.highlight : LightColors.highlight;
    final textPri = isDark ? DarkColors.textPrimary : LightColors.textPrimary;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.sensors_off_rounded, size: 64, color: textMut.withValues(alpha: 0.35)),
            const SizedBox(height: 16),
            Text('No device connected',
              style: TextStyle(color: textPri, fontWeight: FontWeight.w700, fontSize: 17)),
            const SizedBox(height: 8),
            Text(
              'Your ESP32 has not sent any data yet.\nConnect and configure your device to start monitoring.',
              textAlign: TextAlign.center,
              style: TextStyle(color: textMut, fontSize: 13, height: 1.5),
            ),
            const SizedBox(height: 20),
            TextButton.icon(
              onPressed: () => context.go('/settings'),
              icon: Icon(Icons.tune_rounded, size: 16, color: hi),
              label: Text('Open Settings', style: TextStyle(color: hi, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      ),
    );
  }
}

String _fmtDateTime(int timestampMs) {
  final dt = DateTime.fromMillisecondsSinceEpoch(timestampMs).toLocal();
  const mo = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
  return '${mo[dt.month - 1]} ${dt.day} · '
      '${dt.hour.toString().padLeft(2, '0')}:'
      '${dt.minute.toString().padLeft(2, '0')}:'
      '${dt.second.toString().padLeft(2, '0')}';
}

// ── Rain-skip confirmation dialog ─────────────────────────────────────────────
// Shown once per day (tracked via weather_skip_prompted_date) when the forecast
// crosses the rain-skip threshold, so the user decides whether to skip today's
// scheduled irrigation instead of it happening automatically.
void _showRainSkipDialog(BuildContext context, WidgetRef ref, double rainPct, String today) {
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => PopScope(
      canPop: false,
      child: AlertDialog(
        title: const Text('Rain expected today'),
        content: Text(
          'There\'s a ${rainPct.toStringAsFixed(0)}% chance of rain today. '
          'Do you want to skip today\'s scheduled irrigation?',
        ),
        actions: [
          TextButton(
            onPressed: () {
              ref.read(commandProvider.notifier).respondToWeatherSkip(false, today);
              Navigator.pop(ctx);
            },
            child: const Text('Continue as Scheduled'),
          ),
          FilledButton(
            onPressed: () {
              ref.read(commandProvider.notifier).respondToWeatherSkip(true, today);
              Navigator.pop(ctx);
            },
            child: const Text('Skip Today'),
          ),
        ],
      ),
    ),
  );
}

// ── Main body ─────────────────────────────────────────────────────────────────
class _DashboardBody extends ConsumerWidget {
  final TelemetryModel telemetry;
  final bool isDark;
  const _DashboardBody({required this.telemetry, required this.isDark});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t           = telemetry;
    final isAuto      = ref.watch(autoModeProvider).value ?? true;
    final plants      = ref.watch(plantProvider).value ?? PlantDefaults.presets;
    final zoneCount   = ref.watch(zoneCountProvider).value ?? 1;
    final assigns     = ref.watch(zoneAssignmentsProvider).value ?? {0: 'sys_mint'};
    final isDesktop   = MediaQuery.of(context).size.width >= 800;

    final textPri  = isDark ? DarkColors.textPrimary : LightColors.textPrimary;
    final textMut  = isDark ? DarkColors.textMuted   : LightColors.textMuted;
    final hi       = isDark ? DarkColors.highlight   : LightColors.highlight;

    // When rain is expected, ask the user whether to skip today's schedule
    // instead of skipping it automatically. Only prompts once per day.
    ref.listen(weatherForecastProvider, (previous, next) {
      final forecast = next.value;
      if (forecast == null) return;
      if (forecast.todayRainProbabilityPct < AppConstants.kRainSkipProbabilityThreshold) return;

      final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
      final skipState = ref.read(weatherSkipStateProvider).value;
      if (skipState?.promptedDate == today) return;

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        _showRainSkipDialog(context, ref, forecast.todayRainProbabilityPct, today);
      });
    });

    // Telemetry arrays indexed by zone (0-based) — zone N reads moisture sensor N
    final soilPct   = [t.soil1Pct, t.soil2Pct];
    final flowLpm   = [t.flow1Lpm, t.flow2Lpm];
    final pumpState = [t.pump1State, t.pump2State];

    PlantProfile? plantForZone(int z) {
      final id = assigns[z];
      if (id == null) return null;
      try { return plants.firstWhere((p) => p.id == id); } catch (_) { return null; }
    }

    return SafeArea(
      child: CustomScrollView(
        slivers: [
          // ── Compact header ───────────────────────────────────────────────
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Status row
                  Row(
                    children: [
                      _LiveBadge(hi: hi, isStale: t.isStale),
                      const Spacer(),
                      _LiveClock(textMut: textMut),
                      const SizedBox(width: 16),
                      _AutoModeToggle(isAuto: isAuto, isDark: isDark),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // Single-line compact title
                  Text('Control Dashboard',
                      style: TextStyle(
                          fontSize: 26, fontWeight: FontWeight.w800,
                          color: textPri, letterSpacing: -0.8)),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Expanded(
                        child: Text('Real-time greenhouse monitoring & pump control.',
                            style: TextStyle(color: textMut, fontSize: 13)),
                      ),
                      if (t.timestamp > 0)
                        Text(
                          'Updated ${_fmtDateTime(t.timestamp)}',
                          style: TextStyle(color: textMut.withValues(alpha: 0.6), fontSize: 10),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // Env row
                  _EnvRow(telemetry: t, isDark: isDark),
                  const SizedBox(height: 12),
                  // Tank level
                  _TankLevelCard(levelPct: t.tankLevelPct, isDark: isDark),
                  const SizedBox(height: 12),
                  // Weather forecast / rain-skip status
                  _WeatherCard(isDark: isDark),
                ],
              ),
            ),
          ),

          // ── Stale data / device offline banner ───────────────────────────
          if (t.isStale)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                child: _StaleBanner(isDark: isDark),
              ),
            ),

          // ── Alert banner (only show when data is fresh) ───────────────────
          if (t.hasAlert && !t.isStale)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                child: AlertBanner(telemetry: t, isDark: isDark),
              ),
            ),

          // ── Mode label ───────────────────────────────────────────────────
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
              child: Row(
                children: [
                  Icon(isAuto ? Icons.auto_mode_rounded : Icons.touch_app_rounded,
                      size: 13, color: isAuto ? hi : AppColors.warning),
                  const SizedBox(width: 6),
                  Text(
                    isAuto ? 'AUTONOMOUS — Algorithm controls pumps' : 'MANUAL — Direct pump control',
                    style: TextStyle(
                        color: isAuto ? hi : AppColors.warning,
                        fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.4),
                  ),
                ],
              ),
            ),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 12)),

          // ── Zone cards (dynamic: 1-2 zones from Firebase, one per moisture sensor) ───
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 120),
            sliver: isDesktop
                ? SliverGrid.count(
                    crossAxisCount: 2,
                    mainAxisSpacing: 16,
                    crossAxisSpacing: 16,
                    childAspectRatio: 0.88,
                    children: List.generate(zoneCount, (z) => _ZoneCard(
                      zoneNumber: z + 1,
                      plant: plantForZone(z),
                      moisture: soilPct[z],
                      flow: flowLpm[z],
                      pumpState: pumpState[z],
                      isManual: !isAuto,
                      isDark: isDark,
                      onToggle: (v) => ref.read(commandProvider.notifier).setPump(z + 1, v),
                    )),
                  )
                : SliverList(
                    delegate: SliverChildListDelegate([
                      for (int z = 0; z < zoneCount; z++) ...[
                        _ZoneCard(
                          zoneNumber: z + 1,
                          plant: plantForZone(z),
                          moisture: soilPct[z],
                          flow: flowLpm[z],
                          pumpState: pumpState[z],
                          isManual: !isAuto,
                          isDark: isDark,
                          onToggle: (v) => ref.read(commandProvider.notifier).setPump(z + 1, v),
                        ),
                        if (z < zoneCount - 1) const SizedBox(height: 16),
                      ],
                    ]),
                  ),
          ),
        ],
      ),
    );
  }
}

// ── Live / offline badge ──────────────────────────────────────────────────────
class _LiveBadge extends StatelessWidget {
  final Color hi;
  final bool isStale;
  const _LiveBadge({required this.hi, required this.isStale});

  @override
  Widget build(BuildContext context) {
    final color = isStale ? AppColors.critical : hi;
    final label = isStale ? 'OFFLINE' : 'LIVE';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(100),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Container(width: 6, height: 6, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 7),
          Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.5)),
        ],
      ),
    );
  }
}

// ── Live clock (current date + time, updates every second) ───────────────────
class _LiveClock extends StatefulWidget {
  final Color textMut;
  const _LiveClock({required this.textMut});

  @override
  State<_LiveClock> createState() => _LiveClockState();
}

class _LiveClockState extends State<_LiveClock> {
  late DateTime _now;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _now = DateTime.now();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const mo = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
    final timeStr =
        '${_now.hour.toString().padLeft(2, '0')}:'
        '${_now.minute.toString().padLeft(2, '0')}:'
        '${_now.second.toString().padLeft(2, '0')}';
    final dateStr = '${mo[_now.month - 1]} ${_now.day}, ${_now.year}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(timeStr,
            style: TextStyle(
                color: widget.textMut,
                fontSize: 13,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5)),
        Text(dateStr,
            style: TextStyle(
                color: widget.textMut.withValues(alpha: 0.6),
                fontSize: 10)),
      ],
    );
  }
}

// ── Stale data banner ─────────────────────────────────────────────────────────
class _StaleBanner extends StatelessWidget {
  final bool isDark;
  const _StaleBanner({required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(Icons.wifi_off_rounded, color: AppColors.warning, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Device offline — no data received in the last 30 s. '
              'Check that your ESP32 field node is running and the XBee link is active.',
              style: TextStyle(
                color: AppColors.warning,
                fontSize: 12, fontWeight: FontWeight.w600, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Auto/Manual toggle ────────────────────────────────────────────────────────
class _AutoModeToggle extends ConsumerWidget {
  final bool isAuto;
  final bool isDark;
  const _AutoModeToggle({required this.isAuto, required this.isDark});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hi      = isDark ? DarkColors.highlight : LightColors.highlight;
    final textMut = isDark ? DarkColors.textMuted  : LightColors.textMuted;
    return Row(
      children: [
        Text('Auto', style: TextStyle(color: textMut, fontSize: 12, fontWeight: FontWeight.w600)),
        const SizedBox(width: 8),
        Switch.adaptive(
          value: isAuto,
          activeTrackColor: hi.withValues(alpha: 0.4),
          activeThumbColor: hi,
          onChanged: (v) => ref.read(commandProvider.notifier).setAutoMode(v),
        ),
      ],
    );
  }
}

// ── Env row ───────────────────────────────────────────────────────────────────
class _EnvRow extends StatelessWidget {
  final TelemetryModel telemetry;
  final bool isDark;
  const _EnvRow({required this.telemetry, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final elevated = isDark ? DarkColors.surfaceElevated : LightColors.surfaceElevated;
    final textPri  = isDark ? DarkColors.textPrimary     : LightColors.textPrimary;
    final textMut  = isDark ? DarkColors.textMuted       : LightColors.textMuted;

    return Row(
      children: [
        _EnvChip(icon: Icons.thermostat_rounded, iconColor: AppColors.warning,
            value: '${telemetry.tempC.toStringAsFixed(1)}°C', label: 'Temp',
            elevated: elevated, textPri: textPri, textMut: textMut),
        const SizedBox(width: 10),
        _EnvChip(icon: Icons.water_drop_rounded, iconColor: AppColors.water,
            value: '${telemetry.humidityPct.toStringAsFixed(0)}%', label: 'Humidity',
            elevated: elevated, textPri: textPri, textMut: textMut),
      ],
    );
  }
}

class _EnvChip extends StatelessWidget {
  final IconData icon;
  final Color iconColor, elevated, textPri, textMut;
  final String value, label;
  const _EnvChip({required this.icon, required this.iconColor, required this.value,
      required this.label, required this.elevated, required this.textPri, required this.textMut});

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(color: elevated, borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          Icon(icon, color: iconColor, size: 16),
          const SizedBox(width: 8),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(value, style: TextStyle(color: textPri, fontWeight: FontWeight.w700, fontSize: 13)),
            Text(label, style: TextStyle(color: textMut, fontSize: 10)),
          ]),
        ],
      ),
    ),
  );
}

// ── Zone card ─────────────────────────────────────────────────────────────────
class _ZoneCard extends StatelessWidget {
  final int zoneNumber;
  final PlantProfile? plant;
  final double moisture, flow;
  final bool pumpState, isManual, isDark;
  final ValueChanged<bool> onToggle;

  const _ZoneCard({
    required this.zoneNumber, required this.plant,
    required this.moisture, required this.flow,
    required this.pumpState, required this.isManual,
    required this.isDark, required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final surface   = isDark ? DarkColors.surface         : LightColors.surface;
    final border    = isDark ? DarkColors.border          : LightColors.border;
    final elevated  = isDark ? DarkColors.surfaceElevated : LightColors.surfaceElevated;
    final textPri   = isDark ? DarkColors.textPrimary     : LightColors.textPrimary;
    final textMut   = isDark ? DarkColors.textMuted       : LightColors.textMuted;
    final hi        = isDark ? DarkColors.highlight       : LightColors.highlight;

    final plantColor   = plant?.plantType.color ?? hi;
    final plantEmoji   = plant?.plantType.emoji ?? '🪴';
    final plantName    = plant?.name ?? 'No plant assigned';
    final plantTypeStr = plant?.plantType.label ?? 'Go to Plants tab to configure';

    // Closed-loop diagnostics.
    final isDryWell = pumpState && flow < AppConstants.kDryWellThreshold;
    final isLeak    = !pumpState && flow > AppConstants.kLeakFlowThreshold;
    final hasFault  = isDryWell || isLeak;

    final statusColor = hasFault
        ? AppColors.critical
        : pumpState ? AppColors.water : hi.withValues(alpha: 0.5);
    final statusLabel = hasFault
        ? (isDryWell ? 'DRY WELL' : 'LEAK')
        : pumpState ? 'IRRIGATING' : 'IDLE';

    return Container(
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
            color: hasFault ? AppColors.critical.withValues(alpha: 0.45) : border),
        boxShadow: isDark
            ? []
            : [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 18, offset: const Offset(0, 6))],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Card header ────────────────────────────────────────────────
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48, height: 48,
                decoration: BoxDecoration(
                  color: plantColor.withValues(alpha: isDark ? 0.18 : 0.1),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: plantColor.withValues(alpha: 0.25)),
                ),
                child: Center(child: Text(plantEmoji, style: const TextStyle(fontSize: 22))),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Zone $zoneNumber',
                        style: TextStyle(color: textMut, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8)),
                    Text(plantName,
                        style: TextStyle(color: textPri, fontSize: 15, fontWeight: FontWeight.w700, letterSpacing: -0.2),
                        overflow: TextOverflow.ellipsis),
                    Text(plantTypeStr, style: TextStyle(color: textMut, fontSize: 12)),
                  ],
                ),
              ),
              // Status badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(100),
                  border: Border.all(color: statusColor.withValues(alpha: 0.3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(width: 5, height: 5, decoration: BoxDecoration(color: statusColor, shape: BoxShape.circle)),
                    const SizedBox(width: 5),
                    Text(statusLabel, style: TextStyle(color: statusColor, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 0.8)),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          // ── Gauge ─────────────────────────────────────────────────────
          Center(child: OrganicGauge(percent: moisture, title: 'Moisture')),

          // ── Moisture status (vs plant threshold) ───────────────────────
          if (plant != null) ...[
            const SizedBox(height: 10),
            _ThresholdRow(moisture: moisture, plant: plant!, textMut: textMut),
          ],

          const SizedBox(height: 18),

          // ── Bottom: flow + pump toggle ─────────────────────────────────
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(color: elevated, borderRadius: BorderRadius.circular(18)),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(12)),
                  child: Row(
                    children: [
                      Icon(Icons.water_drop_rounded,
                          color: flow > 0.5 ? AppColors.water : textMut, size: 15),
                      const SizedBox(width: 7),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${flow.toStringAsFixed(1)} L/m',
                              style: TextStyle(color: textPri, fontWeight: FontWeight.w700, fontSize: 13)),
                          Text('Flow Rate', style: TextStyle(color: textMut, fontSize: 9)),
                        ],
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                Text('PUMP', style: TextStyle(color: textMut, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1)),
                const SizedBox(width: 8),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: isManual
                      ? null
                      : () => ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Toggle the Auto switch (top right) to Manual mode first.'),
                              duration: Duration(seconds: 3),
                            ),
                          ),
                  child: IgnorePointer(
                    ignoring: !isManual,
                    child: Opacity(
                      opacity: isManual ? 1.0 : 0.4,
                      child: Switch.adaptive(
                        value: pumpState,
                        activeTrackColor: AppColors.water.withValues(alpha: 0.4),
                        activeThumbColor: AppColors.water,
                        onChanged: onToggle,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Water tank level card ─────────────────────────────────────────────────────
class _TankLevelCard extends StatelessWidget {
  final double? levelPct;
  final bool isDark;
  const _TankLevelCard({required this.levelPct, required this.isDark});

  Color _barColor(double pct) {
    if (pct < 10) return AppColors.critical;
    if (pct < 20) return AppColors.warning;
    if (pct < 50) return AppColors.water;
    return AppColors.emerald;
  }

  String _statusLabel(double pct) {
    if (pct < 10) return 'CRITICAL';
    if (pct < 20) return 'LOW';
    if (pct < 80) return 'OK';
    return 'FULL';
  }

  @override
  Widget build(BuildContext context) {
    final elevated = isDark ? DarkColors.surfaceElevated : LightColors.surfaceElevated;
    final textPri  = isDark ? DarkColors.textPrimary     : LightColors.textPrimary;
    final textMut  = isDark ? DarkColors.textMuted       : LightColors.textMuted;

    // No sensor data yet — show placeholder
    if (levelPct == null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: elevated,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Icon(Icons.water_rounded, color: textMut.withValues(alpha: 0.4), size: 16),
            const SizedBox(width: 8),
            Text('Water Tank',
                style: TextStyle(color: textPri, fontSize: 13, fontWeight: FontWeight.w700)),
            const Spacer(),
            Text('No sensor data',
                style: TextStyle(color: textMut, fontSize: 11)),
          ],
        ),
      );
    }

    final barColor = _barColor(levelPct!);
    final fill     = (levelPct! / 100.0).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: elevated,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(Icons.water_rounded, color: barColor, size: 16),
              const SizedBox(width: 8),
              Text('Water Tank',
                  style: TextStyle(
                      color: textPri,
                      fontSize: 13, fontWeight: FontWeight.w700)),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: barColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(100),
                  border: Border.all(color: barColor.withValues(alpha: 0.3)),
                ),
                child: Text(_statusLabel(levelPct!),
                    style: TextStyle(
                        color: barColor,
                        fontSize: 8, fontWeight: FontWeight.w800,
                        letterSpacing: 0.8)),
              ),
              const SizedBox(width: 8),
              Text('${levelPct!.toStringAsFixed(0)}%',
                  style: TextStyle(
                      color: barColor,
                      fontSize: 14, fontWeight: FontWeight.w900)),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(100),
            child: LinearProgressIndicator(
              value: fill,
              minHeight: 6,
              backgroundColor: barColor.withValues(alpha: 0.15),
              valueColor: AlwaysStoppedAnimation<Color>(barColor),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Empty', style: TextStyle(color: textMut, fontSize: 9)),
              Text('Resistive Level Sensor',
                  style: TextStyle(color: textMut, fontSize: 9)),
              Text('Full', style: TextStyle(color: textMut, fontSize: 9)),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Weather forecast / rain-skip card ─────────────────────────────────────────
class _WeatherCard extends ConsumerWidget {
  final bool isDark;
  const _WeatherCard({required this.isDark});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final elevated = isDark ? DarkColors.surfaceElevated : LightColors.surfaceElevated;
    final textPri  = isDark ? DarkColors.textPrimary     : LightColors.textPrimary;
    final textMut  = isDark ? DarkColors.textMuted       : LightColors.textMuted;

    final location = ref.watch(farmLocationProvider).value;

    if (location == null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: elevated, borderRadius: BorderRadius.circular(16)),
        child: Row(
          children: [
            Icon(Icons.location_off_rounded, color: textMut.withValues(alpha: 0.4), size: 16),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Set your farm location in Settings to enable weather-aware irrigation.',
                style: TextStyle(color: textMut, fontSize: 11),
              ),
            ),
          ],
        ),
      );
    }

    final forecastAsync = ref.watch(weatherForecastProvider);

    return forecastAsync.when(
      loading: () => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: elevated, borderRadius: BorderRadius.circular(16)),
        child: Row(
          children: [
            SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: textMut)),
            const SizedBox(width: 10),
            Text('Loading forecast…', style: TextStyle(color: textMut, fontSize: 12)),
          ],
        ),
      ),
      error: (_, _) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: elevated, borderRadius: BorderRadius.circular(16)),
        child: Row(
          children: [
            Icon(Icons.cloud_off_rounded, color: textMut.withValues(alpha: 0.4), size: 16),
            const SizedBox(width: 8),
            Text('Weather forecast unavailable', style: TextStyle(color: textMut, fontSize: 12)),
          ],
        ),
      ),
      data: (forecast) {
        if (forecast == null) return const SizedBox.shrink();

        final info = weatherCodeInfo(forecast.weatherCode);
        final rainExpected = forecast.todayRainProbabilityPct >= AppConstants.kRainSkipProbabilityThreshold;
        final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
        final skipState = ref.watch(weatherSkipStateProvider).value;
        final responded = rainExpected && skipState?.promptedDate == today;
        final willSkip = responded && skipState!.skip && skipState.date == today;

        void respond(bool skip) =>
            ref.read(commandProvider.notifier).respondToWeatherSkip(skip, today);

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: elevated,
            borderRadius: BorderRadius.circular(16),
            border: rainExpected ? Border.all(color: AppColors.water.withValues(alpha: 0.3)) : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(info.icon, color: AppColors.water, size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${forecast.currentTempC.toStringAsFixed(1)}°C · ${info.label}',
                            style: TextStyle(color: textPri, fontSize: 13, fontWeight: FontWeight.w700)),
                        Text(location.label.isNotEmpty ? location.label : 'Farm location',
                            style: TextStyle(color: textMut, fontSize: 10)),
                      ],
                    ),
                  ),
                  Text('${forecast.todayRainProbabilityPct.toStringAsFixed(0)}% rain',
                      style: TextStyle(
                          color: rainExpected ? AppColors.water : textMut,
                          fontSize: 12, fontWeight: FontWeight.w700)),
                ],
              ),
              if (rainExpected) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.umbrella_rounded, color: AppColors.water, size: 14),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        !responded
                            ? 'Rain expected today — skip today\'s scheduled irrigation?'
                            : willSkip
                                ? 'Rain expected — today\'s scheduled irrigation will be skipped.'
                                : 'Rain expected — irrigation will continue as scheduled.',
                        style: TextStyle(color: AppColors.water, fontSize: 11, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: !responded
                      ? [
                          _WeatherActionButton(label: 'Continue as Scheduled', onTap: () => respond(false)),
                          const SizedBox(width: 6),
                          _WeatherActionButton(label: 'Skip Today', onTap: () => respond(true), filled: true),
                        ]
                      : [
                          _WeatherActionButton(
                            label: willSkip ? 'Continue Anyway' : 'Skip Today',
                            onTap: () => respond(!willSkip),
                          ),
                        ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

// ── Compact action pill for the weather card's skip/continue choices ─────────
class _WeatherActionButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final bool filled;
  const _WeatherActionButton({required this.label, required this.onTap, this.filled = false});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: filled ? AppColors.water : AppColors.water.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(label,
            style: TextStyle(
              color: filled ? Colors.white : AppColors.water,
              fontSize: 11, fontWeight: FontWeight.w700,
            )),
      ),
    );
  }
}

class _ThresholdRow extends StatelessWidget {
  final double moisture;
  final PlantProfile plant;
  final Color textMut;
  const _ThresholdRow({required this.moisture, required this.plant, required this.textMut});

  @override
  Widget build(BuildContext context) {
    final statusColor = moisture < plant.minMoisture
        ? AppColors.critical
        : moisture >= plant.targetMoisture
            ? AppColors.emerald
            : AppColors.water;
    final statusText = moisture < plant.minMoisture
        ? 'Below threshold — irrigation needed'
        : moisture >= plant.targetMoisture
            ? 'Optimal moisture level reached'
            : 'Within target range';

    return Row(
      children: [
        Container(width: 6, height: 6, decoration: BoxDecoration(color: statusColor, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(statusText, style: TextStyle(color: textMut, fontSize: 11, fontWeight: FontWeight.w500)),
      ],
    );
  }
}
