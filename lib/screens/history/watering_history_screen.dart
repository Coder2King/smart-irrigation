import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart';

import '../../models/watering_event_model.dart';
import '../../providers/theme_provider.dart';
import '../../providers/watering_history_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/history_pdf.dart';

/// Full-screen log of completed watering sessions (trigger, duration,
/// moisture before/after, volume used) for a user-selectable date range,
/// with a PDF export action.
class WateringHistoryScreen extends ConsumerStatefulWidget {
  const WateringHistoryScreen({super.key});

  @override
  ConsumerState<WateringHistoryScreen> createState() => _WateringHistoryScreenState();
}

class _WateringHistoryScreenState extends ConsumerState<WateringHistoryScreen> {
  late DateTimeRange _range;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    final today = DateTime.now();
    final start = DateTime(today.year, today.month, today.day).subtract(const Duration(days: 6));
    final end = DateTime(today.year, today.month, today.day, 23, 59, 59);
    _range = DateTimeRange(start: start, end: end);
  }

  Future<void> _pickRange() async {
    final isDark = ref.read(isDarkModeProvider);
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024, 1, 1),
      lastDate: DateTime.now(),
      initialDateRange: _range,
      builder: (context, child) => Theme(
        data: isDark ? AppTheme.darkTheme : AppTheme.lightTheme,
        child: child!,
      ),
    );
    if (picked == null) return;
    setState(() {
      _range = DateTimeRange(
        start: DateTime(picked.start.year, picked.start.month, picked.start.day),
        end: DateTime(picked.end.year, picked.end.month, picked.end.day, 23, 59, 59),
      );
    });
  }

  Future<void> _export(List<WateringEvent> events) async {
    setState(() => _exporting = true);
    try {
      await shareHistoryPdf(range: _range, events: events);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Export failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = ref.watch(isDarkModeProvider);
    final eventsAsync = ref.watch(wateringHistoryProvider(_range));

    final textPri = isDark ? DarkColors.textPrimary : LightColors.textPrimary;
    final hi = isDark ? DarkColors.highlight : LightColors.highlight;
    final events = eventsAsync.value ?? const <WateringEvent>[];

    return Scaffold(
      backgroundColor: isDark ? DarkColors.background : LightColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text('Watering History',
            style: TextStyle(color: textPri, fontWeight: FontWeight.w700, fontSize: 17)),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Export as PDF',
            onPressed: _exporting || events.isEmpty ? null : () => _export(events),
            icon: _exporting
                ? SizedBox(
                    width: 18, height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: hi),
                  )
                : Icon(Icons.ios_share_rounded, color: hi),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 0),
              child: _DateRangePill(range: _range, isDark: isDark, onTap: _pickRange),
            ),
            if (events.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
                child: _SummaryBar(events: events, isDark: isDark),
              ),
            Expanded(
              child: eventsAsync.when(
                loading: () => Center(child: CircularProgressIndicator(color: hi)),
                error: (e, _) => Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Failed to load watering history.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppColors.critical, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 8),
                        Text('$e',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppColors.critical.withValues(alpha: 0.7), fontSize: 11)),
                      ],
                    ),
                  ),
                ),
                data: (events) => events.isEmpty
                    ? _EmptyState(isDark: isDark)
                    : _HistoryList(events: events, isDark: isDark),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _formatDuration(Duration d) {
  if (d.inMinutes >= 1) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    return s > 0 ? '${m}m ${s}s' : '${m}m';
  }
  return '${d.inSeconds}s';
}

// ── Date range pill ───────────────────────────────────────────────────────────
class _DateRangePill extends StatelessWidget {
  final DateTimeRange range;
  final bool isDark;
  final VoidCallback onTap;
  const _DateRangePill({required this.range, required this.isDark, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final surface = isDark ? DarkColors.surface : LightColors.surface;
    final border = isDark ? DarkColors.border : LightColors.border;
    final textPri = isDark ? DarkColors.textPrimary : LightColors.textPrimary;
    final hi = isDark ? DarkColors.highlight : LightColors.highlight;

    final fmt = DateFormat('MMM d, yyyy');
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: border),
        ),
        child: Row(
          children: [
            Icon(Icons.calendar_month_rounded, size: 18, color: hi),
            const SizedBox(width: 10),
            Expanded(
              child: Text('${fmt.format(range.start)}  –  ${fmt.format(range.end)}',
                  style: TextStyle(color: textPri, fontSize: 13, fontWeight: FontWeight.w700)),
            ),
            Icon(Icons.expand_more_rounded, size: 18, color: hi),
          ],
        ),
      ),
    );
  }
}

// ── Summary bar ────────────────────────────────────────────────────────────────
class _SummaryBar extends StatelessWidget {
  final List<WateringEvent> events;
  final bool isDark;
  const _SummaryBar({required this.events, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final elevated = isDark ? DarkColors.surfaceElevated : LightColors.surfaceElevated;
    final border = isDark ? DarkColors.border : LightColors.border;
    final textPri = isDark ? DarkColors.textPrimary : LightColors.textPrimary;
    final textMut = isDark ? DarkColors.textMuted : LightColors.textMuted;
    final hi = isDark ? DarkColors.highlight : LightColors.highlight;

    final totalVolume = events.fold<double>(0, (sum, e) => sum + e.volumeL);
    final totalDuration = events.fold<Duration>(Duration.zero, (sum, e) => sum + e.duration);

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: elevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          _SummaryStat(icon: Icons.water_drop_rounded, color: AppColors.water,
              value: '${events.length}', label: 'Sessions',
              textPri: textPri, textMut: textMut),
          _SummaryDivider(isDark: isDark),
          _SummaryStat(icon: Icons.opacity_rounded, color: hi,
              value: '${totalVolume.toStringAsFixed(1)} L', label: 'Volume',
              textPri: textPri, textMut: textMut),
          _SummaryDivider(isDark: isDark),
          _SummaryStat(icon: Icons.timer_outlined, color: AppColors.emerald,
              value: _formatDuration(totalDuration), label: 'Runtime',
              textPri: textPri, textMut: textMut),
        ],
      ),
    );
  }
}

class _SummaryStat extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String value, label;
  final Color textPri, textMut;
  const _SummaryStat({required this.icon, required this.color, required this.value,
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

class _SummaryDivider extends StatelessWidget {
  final bool isDark;
  const _SummaryDivider({required this.isDark});

  @override
  Widget build(BuildContext context) =>
      Container(width: 1, height: 32, color: isDark ? DarkColors.border : LightColors.border);
}

// ── History list, grouped by day ────────────────────────────────────────────────
class _HistoryList extends StatelessWidget {
  final List<WateringEvent> events;
  final bool isDark;
  const _HistoryList({required this.events, required this.isDark});

  @override
  Widget build(BuildContext context) {
    // `events` arrives sorted by startTime descending — group consecutive
    // entries by calendar day, preserving that order.
    final groups = <DateTime, List<WateringEvent>>{};
    for (final e in events) {
      final day = DateTime(e.startTime.year, e.startTime.month, e.startTime.day);
      groups.putIfAbsent(day, () => []).add(e);
    }
    final days = groups.keys.toList();

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 40),
      itemCount: days.length,
      itemBuilder: (context, i) {
        final day = days[i];
        final dayEvents = groups[day]!;
        return Padding(
          padding: EdgeInsets.only(top: i == 0 ? 0 : 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _DayHeader(day: day, isDark: isDark),
              const SizedBox(height: 10),
              for (final e in dayEvents) _EventCard(event: e, isDark: isDark),
            ],
          ),
        );
      },
    );
  }
}

class _DayHeader extends StatelessWidget {
  final DateTime day;
  final bool isDark;
  const _DayHeader({required this.day, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final textPri = isDark ? DarkColors.textPrimary : LightColors.textPrimary;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));

    String label;
    if (day == today) {
      label = 'Today';
    } else if (day == yesterday) {
      label = 'Yesterday';
    } else {
      label = DateFormat('EEEE, MMM d').format(day);
    }

    return Text(label,
        style: TextStyle(color: textPri, fontSize: 14, fontWeight: FontWeight.w800, letterSpacing: -0.2));
  }
}

class _EventCard extends StatelessWidget {
  final WateringEvent event;
  final bool isDark;
  const _EventCard({required this.event, required this.isDark});

  static (String, IconData, Color) _triggerInfo(String trigger) => switch (trigger) {
        'schedule' => ('Scheduled', Icons.event_available_rounded, AppColors.water),
        'auto' => ('Auto', Icons.auto_mode_rounded, AppColors.emerald),
        _ => ('Manual', Icons.touch_app_rounded, AppColors.sun),
      };

  @override
  Widget build(BuildContext context) {
    final surface = isDark ? DarkColors.surface : LightColors.surface;
    final border = isDark ? DarkColors.border : LightColors.border;
    final textPri = isDark ? DarkColors.textPrimary : LightColors.textPrimary;
    final textMut = isDark ? DarkColors.textMuted : LightColors.textMuted;
    final hi = isDark ? DarkColors.highlight : LightColors.highlight;

    final (triggerLabel, triggerIcon, triggerColor) = _triggerInfo(event.trigger);
    final timeFmt = DateFormat('HH:mm');

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: event.ongoing ? hi : border, width: event.ongoing ? 1.5 : 1),
        boxShadow: isDark
            ? []
            : [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: triggerColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(triggerIcon, size: 12, color: triggerColor),
                    const SizedBox(width: 4),
                    Text(triggerLabel,
                        style: TextStyle(color: triggerColor, fontSize: 11, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
              if (event.ongoing) ...[
                const SizedBox(width: 6),
                _LiveBadge(color: hi),
              ],
              const Spacer(),
              Text(
                event.ongoing
                    ? '${timeFmt.format(event.startTime)} – now'
                    : '${timeFmt.format(event.startTime)} – ${timeFmt.format(event.endTime)}',
                style: TextStyle(color: textMut, fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Icon(Icons.eco_rounded, size: 14, color: AppColors.emerald),
              const SizedBox(width: 6),
              Text('${event.startMoisturePct.toStringAsFixed(0)}%',
                  style: TextStyle(color: textPri, fontWeight: FontWeight.w700, fontSize: 13)),
              Icon(Icons.arrow_right_alt_rounded, size: 18, color: textMut),
              Text(
                event.ongoing ? '${event.endMoisturePct.toStringAsFixed(0)}%…' : '${event.endMoisturePct.toStringAsFixed(0)}%',
                style: TextStyle(color: textPri, fontWeight: FontWeight.w700, fontSize: 13),
              ),
              const Spacer(),
              Icon(Icons.timer_outlined, size: 14, color: textMut),
              const SizedBox(width: 4),
              Text(_formatDuration(event.duration),
                  style: TextStyle(color: textMut, fontSize: 12, fontWeight: FontWeight.w600)),
              const SizedBox(width: 14),
              Icon(Icons.water_drop_rounded, size: 14, color: AppColors.water),
              const SizedBox(width: 4),
              Text('${event.volumeL.toStringAsFixed(2)} L',
                  style: TextStyle(color: textPri, fontSize: 12, fontWeight: FontWeight.w700)),
            ],
          ),
        ],
      ),
    );
  }
}

// ── "Live" badge for in-progress sessions ───────────────────────────────────────
// A small pulsing dot + "LIVE" label shown on watering_history entries that the
// gateway is still actively refreshing (ongoing: true), so the user can see at a
// glance which session is the one currently running.
class _LiveBadge extends StatefulWidget {
  final Color color;
  const _LiveBadge({required this.color});

  @override
  State<_LiveBadge> createState() => _LiveBadgeState();
}

class _LiveBadgeState extends State<_LiveBadge> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
      ..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: widget.color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FadeTransition(
            opacity: _controller,
            child: Container(
              width: 6, height: 6,
              decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
            ),
          ),
          const SizedBox(width: 4),
          Text('LIVE', style: TextStyle(color: widget.color, fontSize: 11, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

// ── Empty state ───────────────────────────────────────────────────────────────
class _EmptyState extends StatelessWidget {
  final bool isDark;
  const _EmptyState({required this.isDark});

  @override
  Widget build(BuildContext context) {
    final textMut = isDark ? DarkColors.textMuted : LightColors.textMuted;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 48),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SvgPicture.asset('assets/images/empty_history.svg', width: 120, height: 120),
            const SizedBox(height: 16),
            Text('No watering sessions',
                style: TextStyle(color: textMut, fontWeight: FontWeight.w600, fontSize: 16)),
            const SizedBox(height: 6),
            Text('No irrigation events were recorded in this date range.',
                textAlign: TextAlign.center,
                style: TextStyle(color: textMut.withValues(alpha: 0.6), fontSize: 13)),
          ],
        ),
      ),
    );
  }
}
