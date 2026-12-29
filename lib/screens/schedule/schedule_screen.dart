import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart';
import '../../constants/app_constants.dart';
import '../../models/schedule_model.dart';
import '../../providers/command_provider.dart';
import '../../providers/schedule_provider.dart';
import '../../providers/theme_provider.dart';
import '../../providers/weather_provider.dart';
import '../../theme/app_theme.dart';

class ScheduleScreen extends ConsumerWidget {
  const ScheduleScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark         = ref.watch(isDarkModeProvider);
    final schedulesAsync = ref.watch(scheduleProvider);
    final hi             = isDark ? DarkColors.highlight : LightColors.highlight;

    void openSheet(ScheduleModel? initial) {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        useSafeArea: true,
        builder: (_) => _ScheduleSheet(initial: initial, isDark: isDark),
      );
    }

    return Scaffold(
      body: schedulesAsync.when(
        loading: () => Center(child: CircularProgressIndicator(color: hi)),
        error:   (e, _) => _ErrorState(isDark: isDark),
        data:    (schedules) => _Body(
          schedules:   schedules,
          isDark:      isDark,
          onOpenSheet: openSheet,
        ),
      ),
      // Extra bottom padding clears the floating pill nav bar in MainScaffold
      // (68px + 12px margin) so the FAB stays tappable above it.
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 80),
        child: FloatingActionButton(
          heroTag: 'schedule_fab',
          onPressed: () => openSheet(null),
          backgroundColor: hi,
          foregroundColor: Colors.white,
          elevation: 4,
          child: const Icon(Icons.add_rounded),
        ),
      ),
    );
  }
}

// ── Error state ───────────────────────────────────────────────────────────────
class _ErrorState extends StatelessWidget {
  final bool isDark;
  const _ErrorState({required this.isDark});

  @override
  Widget build(BuildContext context) {
    final textMut = isDark ? DarkColors.textMuted : LightColors.textMuted;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.cloud_off_rounded, size: 48, color: textMut.withValues(alpha: 0.4)),
          const SizedBox(height: 12),
          Text('Failed to load schedules', style: TextStyle(color: textMut)),
        ],
      ),
    );
  }
}

// ── Rain-skip banner ─────────────────────────────────────────────────────────
class _RainSkipBanner extends ConsumerWidget {
  final bool isDark;
  const _RainSkipBanner({required this.isDark});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final forecast = ref.watch(weatherForecastProvider).value;
    if (forecast == null) return const SizedBox.shrink();
    if (forecast.todayRainProbabilityPct < AppConstants.kRainSkipProbabilityThreshold) {
      return const SizedBox.shrink();
    }

    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final skipState = ref.watch(weatherSkipStateProvider).value;
    final responded = skipState?.promptedDate == today;
    final willSkip = responded && skipState!.skip && skipState.date == today;
    final pct = forecast.todayRainProbabilityPct.toStringAsFixed(0);

    void respond(bool skip) =>
        ref.read(commandProvider.notifier).respondToWeatherSkip(skip, today);

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.water.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.water.withValues(alpha: 0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.umbrella_rounded, color: AppColors.water, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    !responded
                        ? 'Rain expected today ($pct%) — skip scheduled watering?'
                        : willSkip
                            ? 'Rain expected ($pct%) — scheduled watering will be skipped today.'
                            : 'Rain expected ($pct%) — watering will continue as scheduled.',
                    style: TextStyle(
                      color: AppColors.water,
                      fontSize: 12, fontWeight: FontWeight.w600, height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: !responded
                  ? [
                      _RainActionButton(label: 'Continue as Scheduled', onTap: () => respond(false)),
                      const SizedBox(width: 6),
                      _RainActionButton(label: 'Skip Today', onTap: () => respond(true), filled: true),
                    ]
                  : [
                      _RainActionButton(
                        label: willSkip ? 'Continue Anyway' : 'Skip Today',
                        onTap: () => respond(!willSkip),
                      ),
                    ],
            ),
          ],
        ),
      ),
    );
  }
}

// ── Compact action pill for the rain-skip banner's skip/continue choices ─────
class _RainActionButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final bool filled;
  const _RainActionButton({required this.label, required this.onTap, this.filled = false});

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

// ── Body ──────────────────────────────────────────────────────────────────────
class _Body extends ConsumerWidget {
  final List<ScheduleModel> schedules;
  final bool isDark;
  final void Function(ScheduleModel?) onOpenSheet;
  const _Body({required this.schedules, required this.isDark, required this.onOpenSheet});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textPri = isDark ? DarkColors.textPrimary : LightColors.textPrimary;
    final textMut = isDark ? DarkColors.textMuted   : LightColors.textMuted;

    return SafeArea(
      child: CustomScrollView(
        slivers: [
          // ── Header ────────────────────────────────────────────────────
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Irrigation Schedule',
                      style: TextStyle(
                          fontSize: 26, fontWeight: FontWeight.w800,
                          color: textPri, letterSpacing: -0.8)),
                  const SizedBox(height: 4),
                  Text('Plan when and how much to water each zone.',
                      style: TextStyle(color: textMut, fontSize: 13)),
                ],
              ),
            ),
          ),

          // ── Rain-skip banner ──────────────────────────────────────────
          SliverToBoxAdapter(child: _RainSkipBanner(isDark: isDark)),

          if (schedules.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: _EmptyState(isDark: isDark),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 120),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (ctx, i) => Padding(
                    padding: EdgeInsets.only(
                        bottom: i < schedules.length - 1 ? 14 : 0),
                    child: _ScheduleCard(
                      schedule: schedules[i],
                      isDark:   isDark,
                      onEdit:   () => onOpenSheet(schedules[i]),
                      onToggle: () => ref
                          .read(scheduleNotifierProvider.notifier)
                          .toggleActive(schedules[i]),
                      onDelete: () async {
                        final ok = await _confirmDelete(context, isDark);
                        if (ok && context.mounted) {
                          ref
                              .read(scheduleNotifierProvider.notifier)
                              .deleteSchedule(schedules[i].id);
                        }
                      },
                    ),
                  ),
                  childCount: schedules.length,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

Future<bool> _confirmDelete(BuildContext context, bool isDark) async {
  final surface = isDark ? DarkColors.surface     : LightColors.surface;
  final textPri = isDark ? DarkColors.textPrimary : LightColors.textPrimary;
  final textMut = isDark ? DarkColors.textMuted   : LightColors.textMuted;

  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text('Delete Schedule?',
          style: TextStyle(color: textPri, fontWeight: FontWeight.w700)),
      content: Text('This schedule will be permanently removed.',
          style: TextStyle(color: textMut, fontSize: 14)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text('Cancel', style: TextStyle(color: textMut)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Delete',
              style: TextStyle(
                  color: AppColors.critical, fontWeight: FontWeight.w700)),
        ),
      ],
    ),
  );
  return result ?? false;
}

// ── Empty state ───────────────────────────────────────────────────────────────
class _EmptyState extends StatelessWidget {
  final bool isDark;
  const _EmptyState({required this.isDark});

  @override
  Widget build(BuildContext context) {
    final textPri = isDark ? DarkColors.textPrimary : LightColors.textPrimary;
    final textMut = isDark ? DarkColors.textMuted   : LightColors.textMuted;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SvgPicture.asset('assets/images/empty_calendar.svg', width: 120, height: 120),
            const SizedBox(height: 20),
            Text('No schedules yet',
                style: TextStyle(
                    color: textPri, fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(
              'Tap + to create a watering schedule.\nChoose time, volume, or moisture target.',
              textAlign: TextAlign.center,
              style: TextStyle(color: textMut, fontSize: 13, height: 1.5),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Schedule card ─────────────────────────────────────────────────────────────
class _ScheduleCard extends StatelessWidget {
  final ScheduleModel schedule;
  final bool isDark;
  final VoidCallback onEdit;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  const _ScheduleCard({
    required this.schedule,
    required this.isDark,
    required this.onEdit,
    required this.onToggle,
    required this.onDelete,
  });

  static const _dayLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  Color _typeColor(bool isDark) => switch (schedule.type) {
        ScheduleType.time     => isDark ? DarkColors.highlight : LightColors.highlight,
        ScheduleType.volume   => AppColors.water,
        ScheduleType.moisture => AppColors.emerald,
      };

  IconData get _typeIcon => switch (schedule.type) {
        ScheduleType.time     => Icons.schedule_rounded,
        ScheduleType.volume   => Icons.water_drop_rounded,
        ScheduleType.moisture => Icons.eco_rounded,
      };

  String get _typeLabel => switch (schedule.type) {
        ScheduleType.time     => 'TIME',
        ScheduleType.volume   => 'VOLUME',
        ScheduleType.moisture => 'MOISTURE',
      };

  String _fmtDate(String? date) {
    if (date == null || date.isEmpty) return '';
    try {
      final p  = date.split('-');
      final dt = DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
      const mo = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
      return '${mo[dt.month - 1]} ${dt.day} · ';
    } catch (_) { return ''; }
  }

  String get _summary => switch (schedule.type) {
        ScheduleType.time => () {
            final d    = _fmtDate(schedule.repeatDays.isEmpty ? schedule.scheduledDate : null);
            final t    = schedule.scheduledTime ?? '--:--';
            final mins = schedule.durationMinutes ?? 0;
            final rep  = schedule.repeatDays.isEmpty ? 'one-time' : 'recurring';
            return '${d}At $t · $mins min ($rep)';
          }(),
        ScheduleType.volume => () {
            final d = _fmtDate(schedule.scheduledDate);
            final l = schedule.targetLiters?.toStringAsFixed(1) ?? '0';
            final t = schedule.scheduledTime ?? '--:--';
            return '${d}At $t · Stop after ${l}L';
          }(),
        ScheduleType.moisture => () {
            final d = _fmtDate(schedule.scheduledDate);
            final m = schedule.targetMoisturePct?.toStringAsFixed(0) ?? '0';
            final t = schedule.scheduledTime ?? '--:--';
            return '${d}At $t · Target $m% moisture';
          }(),
      };

  @override
  Widget build(BuildContext context) {
    final surface   = isDark ? DarkColors.surface         : LightColors.surface;
    final border    = isDark ? DarkColors.border          : LightColors.border;
    final elevated  = isDark ? DarkColors.surfaceElevated : LightColors.surfaceElevated;
    final textPri   = isDark ? DarkColors.textPrimary     : LightColors.textPrimary;
    final textMut   = isDark ? DarkColors.textMuted       : LightColors.textMuted;
    final hi        = isDark ? DarkColors.highlight       : LightColors.highlight;
    final typeColor = _typeColor(isDark);

    return Opacity(
      opacity: schedule.isActive ? 1.0 : 0.6,
      child: Container(
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: border),
          boxShadow: isDark
              ? []
              : [BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 18, offset: const Offset(0, 6))],
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Card header ──────────────────────────────────────────
            Row(
              children: [
                Container(
                  width: 44, height: 44,
                  decoration: BoxDecoration(
                    color: typeColor.withValues(alpha: isDark ? 0.18 : 0.1),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: typeColor.withValues(alpha: 0.25)),
                  ),
                  child: Icon(_typeIcon, color: typeColor, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(schedule.label,
                                style: TextStyle(
                                    color: textPri, fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.2),
                                overflow: TextOverflow.ellipsis),
                          ),
                          const SizedBox(width: 8),
                          _TypeBadge(label: _typeLabel, color: typeColor),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(_summary,
                          style: TextStyle(color: textMut, fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),

            // ── Day chips (time-based only) ──────────────────────────
            if (schedule.type == ScheduleType.time) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  for (int i = 0; i < 7; i++)
                    Padding(
                      padding: const EdgeInsets.only(right: 5),
                      child: _DayChip(
                        label:  _dayLabels[i],
                        active: schedule.repeatDays.contains(i),
                        isDark: isDark,
                        hi:     hi,
                      ),
                    ),
                  const Spacer(),
                  if (schedule.repeatDays.isEmpty)
                    Text('One-time',
                        style: TextStyle(
                            color: textMut,
                            fontSize: 10, fontWeight: FontWeight.w600)),
                ],
              ),
            ],

            const SizedBox(height: 14),

            // ── Footer: zone chip + controls ─────────────────────────
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: elevated,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.layers_rounded, size: 13, color: hi),
                        const SizedBox(width: 6),
                        Text('Zone ${schedule.zone}',
                            style: TextStyle(
                                color: textPri,
                                fontSize: 12,
                                fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: Icon(Icons.delete_outline_rounded,
                        size: 18,
                        color: AppColors.critical.withValues(alpha: 0.7)),
                    tooltip: 'Delete',
                    onPressed: onDelete,
                    padding: EdgeInsets.zero,
                    constraints:
                        const BoxConstraints(minWidth: 36, minHeight: 36),
                  ),
                  IconButton(
                    icon: Icon(Icons.edit_rounded, size: 18, color: textMut),
                    tooltip: 'Edit',
                    onPressed: onEdit,
                    padding: EdgeInsets.zero,
                    constraints:
                        const BoxConstraints(minWidth: 36, minHeight: 36),
                  ),
                  Text('Active',
                      style: TextStyle(
                          color: textMut,
                          fontSize: 11, fontWeight: FontWeight.w600)),
                  const SizedBox(width: 4),
                  Switch.adaptive(
                    value: schedule.isActive,
                    activeTrackColor: hi.withValues(alpha: 0.4),
                    activeThumbColor: hi,
                    onChanged: (_) => onToggle(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TypeBadge extends StatelessWidget {
  final String label;
  final Color color;
  const _TypeBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) => Container(
        padding:
            const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(100),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Text(label,
            style: TextStyle(
                color: color,
                fontSize: 8,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8)),
      );
}

class _DayChip extends StatelessWidget {
  final String label;
  final bool active;
  final bool isDark;
  final Color hi;
  const _DayChip(
      {required this.label,
      required this.active,
      required this.isDark,
      required this.hi});

  @override
  Widget build(BuildContext context) {
    final textMut = isDark ? DarkColors.textMuted : LightColors.textMuted;
    return Container(
      width: 22, height: 22,
      decoration: BoxDecoration(
        color: active ? hi.withValues(alpha: 0.18) : Colors.transparent,
        shape: BoxShape.circle,
        border: active
            ? Border.all(color: hi.withValues(alpha: 0.4))
            : null,
      ),
      child: Center(
        child: Text(label,
            style: TextStyle(
                color: active ? hi : textMut,
                fontSize: 9, fontWeight: FontWeight.w700)),
      ),
    );
  }
}

// ── Add / Edit bottom sheet ───────────────────────────────────────────────────
class _ScheduleSheet extends ConsumerStatefulWidget {
  final ScheduleModel? initial;
  final bool isDark;
  const _ScheduleSheet({required this.initial, required this.isDark});

  @override
  ConsumerState<_ScheduleSheet> createState() => _ScheduleSheetState();
}

class _ScheduleSheetState extends ConsumerState<_ScheduleSheet> {
  final _labelCtrl    = TextEditingController();
  final _durationCtrl = TextEditingController();
  final _litersCtrl   = TextEditingController();

  late ScheduleType _type;
  late List<int>    _repeatDays;
  late double       _targetMoisture;
  late String       _scheduledTime;
  late String       _scheduledDate;   // "YYYY-MM-DD"
  bool              _saving = false;

  bool get _isEdit => widget.initial != null;

  String _todayStr() {
    final d = DateTime.now();
    return '${d.year}-${d.month.toString().padLeft(2,'0')}-${d.day.toString().padLeft(2,'0')}';
  }

  String get _dateDisplay {
    try {
      final p = _scheduledDate.split('-');
      final dt = DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
      const mo = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
      return '${mo[dt.month - 1]} ${dt.day}';
    } catch (_) { return 'Today'; }
  }

  @override
  void initState() {
    super.initState();
    final s = widget.initial;
    _type           = s?.type              ?? ScheduleType.time;
    _repeatDays     = List<int>.from(s?.repeatDays ?? []);
    _targetMoisture = s?.targetMoisturePct ?? 60.0;
    _scheduledTime  = s?.scheduledTime     ?? '07:00';
    _scheduledDate  = (s?.scheduledDate?.isNotEmpty == true) ? s!.scheduledDate! : _todayStr();
    _labelCtrl.text    = s?.label              ?? '';
    _durationCtrl.text = (s?.durationMinutes ?? 15).toString();
    _litersCtrl.text   = (s?.targetLiters ?? 5.0).toStringAsFixed(1);
  }

  @override
  void dispose() {
    _labelCtrl.dispose();
    _durationCtrl.dispose();
    _litersCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final parts = _scheduledTime.split(':');
    final init  = TimeOfDay(
      hour:   int.tryParse(parts[0]) ?? 7,
      minute: int.tryParse(parts[1]) ?? 0,
    );
    final picked = await showTimePicker(context: context, initialTime: init);
    if (picked != null) {
      setState(() {
        _scheduledTime =
            '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
      });
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    DateTime initial;
    try {
      final p = _scheduledDate.split('-');
      initial = DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
    } catch (_) { initial = now; }

    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(now) ? now : initial,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 3),
    );
    if (picked != null) {
      setState(() {
        _scheduledDate =
            '${picked.year}-${picked.month.toString().padLeft(2,'0')}-${picked.day.toString().padLeft(2,'0')}';
      });
    }
  }

  Future<void> _save() async {
    final label = _labelCtrl.text.trim();
    if (label.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a schedule name.')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final notifier = ref.read(scheduleNotifierProvider.notifier);
      final now      = DateTime.now().millisecondsSinceEpoch;

      final schedule = ScheduleModel(
        id:                _isEdit ? widget.initial!.id : '',
        zone:              1,
        type:              _type,
        label:             label,
        isActive:          _isEdit ? widget.initial!.isActive : true,
        // Recurring time-based schedules don't need a specific date
        scheduledDate:     (_type == ScheduleType.time && _repeatDays.isNotEmpty) ? null : _scheduledDate,
        scheduledTime:     _scheduledTime,
        durationMinutes:   int.tryParse(_durationCtrl.text) ?? (_type == ScheduleType.time ? 15 : 30),
        repeatDays:        _type == ScheduleType.time ? List<int>.from(_repeatDays) : const [],
        targetLiters:      _type == ScheduleType.volume
            ? (double.tryParse(_litersCtrl.text) ?? 5.0)
            : null,
        targetMoisturePct: _type == ScheduleType.moisture ? _targetMoisture : null,
        createdAt:         _isEdit ? widget.initial!.createdAt : now,
      );

      if (_isEdit) {
        await notifier.updateSchedule(schedule);
      } else {
        await notifier.addSchedule(schedule);
      }

      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark   = widget.isDark;
    final surface  = isDark ? DarkColors.surface         : LightColors.surface;
    final elevated = isDark ? DarkColors.surfaceElevated : LightColors.surfaceElevated;
    final textPri  = isDark ? DarkColors.textPrimary     : LightColors.textPrimary;
    final textMut  = isDark ? DarkColors.textMuted       : LightColors.textMuted;
    final border   = isDark ? DarkColors.border          : LightColors.border;
    final hi       = isDark ? DarkColors.highlight       : LightColors.highlight;

    return Container(
      decoration: BoxDecoration(
        color: surface,
        borderRadius:
            const BorderRadius.vertical(top: Radius.circular(32)),
      ),
      padding: EdgeInsets.only(
        top: 12,
        left: 24, right: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 32,
      ),
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Drag handle
            Center(
              child: Container(
                width: 36, height: 4,
                decoration: BoxDecoration(
                  color: textMut.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(100),
                ),
              ),
            ),
            const SizedBox(height: 20),

            Text(
              _isEdit ? 'Edit Schedule' : 'New Schedule',
              style: TextStyle(
                  color: textPri,
                  fontSize: 20, fontWeight: FontWeight.w800,
                  letterSpacing: -0.5),
            ),
            const SizedBox(height: 20),

            // ── Name ───────────────────────────────────────────────────
            _Label(text: 'Schedule Name', textMut: textMut),
            const SizedBox(height: 8),
            TextField(
              controller: _labelCtrl,
              style: TextStyle(color: textPri),
              textCapitalization: TextCapitalization.words,
              decoration: _inputDeco(
                  hint: 'e.g. Morning Watering',
                  elevated: elevated, border: border, hi: hi, textMut: textMut),
            ),
            const SizedBox(height: 20),

            // ── Schedule type ──────────────────────────────────────────
            _Label(text: 'Schedule Type', textMut: textMut),
            const SizedBox(height: 8),
            ...ScheduleType.values.map((t) {
              final selected = _type == t;
              final (String lbl, IconData ico, String desc, Color col) =
                  switch (t) {
                ScheduleType.time => (
                    'Time-Based',
                    Icons.schedule_rounded,
                    'Run the pump for a set duration at a specific time',
                    hi,
                  ),
                ScheduleType.volume => (
                    'By Volume',
                    Icons.water_drop_rounded,
                    'Stop after dispensing a target amount of water',
                    AppColors.water,
                  ),
                ScheduleType.moisture => (
                    'By Moisture',
                    Icons.eco_rounded,
                    'Water until the soil reaches a target moisture level',
                    AppColors.emerald,
                  ),
              };
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: GestureDetector(
                  onTap: () => setState(() => _type = t),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: selected
                          ? col.withValues(alpha: 0.08)
                          : elevated,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: selected
                            ? col.withValues(alpha: 0.45)
                            : border,
                        width: selected ? 1.5 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 36, height: 36,
                          decoration: BoxDecoration(
                            color: col.withValues(
                                alpha: selected ? 0.2 : 0.08),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(ico, color: col, size: 18),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(lbl,
                                  style: TextStyle(
                                      color: selected ? col : textPri,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14)),
                              Text(desc,
                                  style: TextStyle(
                                      color: textMut, fontSize: 11)),
                            ],
                          ),
                        ),
                        if (selected)
                          Icon(Icons.check_circle_rounded,
                              color: col, size: 18),
                      ],
                    ),
                  ),
                ),
              );
            }),

            const SizedBox(height: 20),

            // ── Type-specific config ────────────────────────────────────
            if (_type == ScheduleType.time)
              ..._buildTimeConfig(textPri, textMut, elevated, border, hi),
            if (_type == ScheduleType.volume)
              ..._buildVolumeConfig(textPri, textMut, elevated, border, hi),
            if (_type == ScheduleType.moisture)
              ..._buildMoistureConfig(textPri, textMut, elevated, border, hi),

            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.info_outline_rounded,
                    size: 13,
                    color: textMut.withValues(alpha: 0.5)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Schedules are synced to your connected device and executed automatically.',
                    style: TextStyle(
                        color: textMut.withValues(alpha: 0.6),
                        fontSize: 10, height: 1.4),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // ── Save button ─────────────────────────────────────────────
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _saving ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: hi,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  elevation: 0,
                ),
                child: _saving
                    ? SizedBox(
                        width: 20, height: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white.withValues(alpha: 0.8)),
                      )
                    : Text(
                        _isEdit ? 'Save Changes' : 'Create Schedule',
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w700),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Time-based config ───────────────────────────────────────────────────────
  List<Widget> _buildTimeConfig(
      Color textPri, Color textMut, Color elevated, Color border, Color hi) {
    const days = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

    return [
      _Label(text: 'Time-Based Settings', textMut: textMut),
      const SizedBox(height: 12),
      // Date row — only for one-time runs (no repeat days selected)
      if (_repeatDays.isEmpty) ...[
        Row(
          children: [
            Expanded(
              child: _TappableTile(
                icon: Icons.calendar_today_rounded, label: 'Run Date',
                value: _dateDisplay, elevated: elevated, border: border,
                hi: hi, textPri: textPri, textMut: textMut, onTap: _pickDate,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _TappableTile(
                icon: Icons.access_time_rounded, label: 'Start Time',
                value: _scheduledTime, elevated: elevated, border: border,
                hi: hi, textPri: textPri, textMut: textMut, onTap: _pickTime,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _durationCtrl,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: TextStyle(color: textPri, fontWeight: FontWeight.w700, fontSize: 15),
          textAlign: TextAlign.center,
          decoration: _inputDeco(hint: '', elevated: elevated, border: border,
                  hi: hi, textMut: textMut, label: 'Duration (min)')
              .copyWith(contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14)),
        ),
      ] else
        Row(
          children: [
            Expanded(
              child: _TappableTile(
                icon: Icons.access_time_rounded, label: 'Start Time',
                value: _scheduledTime, elevated: elevated, border: border,
                hi: hi, textPri: textPri, textMut: textMut, onTap: _pickTime,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _durationCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: TextStyle(color: textPri, fontWeight: FontWeight.w700, fontSize: 15),
                textAlign: TextAlign.center,
                decoration: _inputDeco(hint: '', elevated: elevated, border: border,
                        hi: hi, textMut: textMut, label: 'Duration (min)')
                    .copyWith(contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14)),
              ),
            ),
          ],
        ),
      const SizedBox(height: 16),
      Row(
        children: [
          Text('Repeat on',
              style: TextStyle(
                  color: textMut,
                  fontSize: 12, fontWeight: FontWeight.w600)),
          const Spacer(),
          if (_repeatDays.isEmpty)
            Text('One-time run',
                style: TextStyle(
                    color: textMut.withValues(alpha: 0.7),
                    fontSize: 11)),
        ],
      ),
      const SizedBox(height: 8),
      Row(
        children: List.generate(7, (i) {
          final active = _repeatDays.contains(i);
          return Expanded(
            child: GestureDetector(
              onTap: () => setState(() {
                if (active) {
                  _repeatDays.remove(i);
                } else {
                  _repeatDays.add(i);
                }
              }),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                margin: EdgeInsets.only(right: i < 6 ? 5 : 0),
                height: 38,
                decoration: BoxDecoration(
                  color: active
                      ? hi.withValues(alpha: 0.15)
                      : elevated,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: active
                        ? hi.withValues(alpha: 0.5)
                        : Colors.transparent,
                    width: 1.5,
                  ),
                ),
                child: Center(
                  child: Text(days[i],
                      style: TextStyle(
                          color: active ? hi : textMut,
                          fontSize: 11, fontWeight: FontWeight.w800)),
                ),
              ),
            ),
          );
        }),
      ),
      const SizedBox(height: 6),
      Text(
        'Leave all days unselected to run once at the chosen time.',
        style: TextStyle(
            color: textMut.withValues(alpha: 0.6), fontSize: 10),
      ),
      const SizedBox(height: 8),
    ];
  }

  // ── Volume-based config ─────────────────────────────────────────────────────
  // ── Volume-based config ─────────────────────────────────────────────────────
  List<Widget> _buildVolumeConfig(
      Color textPri, Color textMut, Color elevated, Color border, Color hi) {
    return [
      _Label(text: 'Volume Settings', textMut: textMut),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: _TappableTile(
              icon: Icons.calendar_today_rounded,
              label: 'Run Date', value: _dateDisplay,
              elevated: elevated, border: border, hi: AppColors.water,
              textPri: textPri, textMut: textMut, onTap: _pickDate,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _TappableTile(
              icon: Icons.access_time_rounded,
              label: 'Start Time', value: _scheduledTime,
              elevated: elevated, border: border, hi: AppColors.water,
              textPri: textPri, textMut: textMut, onTap: _pickTime,
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: TextField(
              controller: _litersCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: TextStyle(color: textPri, fontWeight: FontWeight.w700),
              decoration: _inputDeco(
                hint: 'e.g. 5.0', elevated: elevated, border: border,
                hi: AppColors.water, textMut: textMut,
                label: 'Target Volume', suffix: 'L',
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: _durationCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: TextStyle(color: textPri, fontWeight: FontWeight.w700),
              decoration: _inputDeco(
                hint: 'e.g. 30', elevated: elevated, border: border,
                hi: AppColors.water, textMut: textMut, label: 'Max Duration (min)',
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Text(
        'Pump stops after the target volume is delivered, or the max duration elapses.',
        style: TextStyle(color: textMut.withValues(alpha: 0.6), fontSize: 11, height: 1.4),
      ),
      const SizedBox(height: 8),
    ];
  }

  // ── Moisture-based config ───────────────────────────────────────────────────
  List<Widget> _buildMoistureConfig(
      Color textPri, Color textMut, Color elevated, Color border, Color hi) {
    return [
      _Label(text: 'Moisture Target', textMut: textMut),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: _TappableTile(
              icon: Icons.calendar_today_rounded,
              label: 'Run Date', value: _dateDisplay,
              elevated: elevated, border: border, hi: AppColors.emerald,
              textPri: textPri, textMut: textMut, onTap: _pickDate,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _TappableTile(
              icon: Icons.access_time_rounded,
              label: 'Start Time', value: _scheduledTime,
              elevated: elevated, border: border, hi: AppColors.emerald,
              textPri: textPri, textMut: textMut, onTap: _pickTime,
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: TextField(
              controller: _durationCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: TextStyle(color: textPri, fontWeight: FontWeight.w700),
              decoration: _inputDeco(
                hint: 'e.g. 30', elevated: elevated, border: border,
                hi: AppColors.emerald, textMut: textMut, label: 'Max Duration (min)',
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          Icon(Icons.eco_rounded, color: AppColors.emerald, size: 18),
          const SizedBox(width: 10),
          Text('Stop when soil reaches',
              style: TextStyle(color: textMut, fontSize: 13, fontWeight: FontWeight.w600)),
          const Spacer(),
          Text(
            '${_targetMoisture.toStringAsFixed(0)}%',
            style: const TextStyle(color: AppColors.emerald, fontSize: 22, fontWeight: FontWeight.w900),
          ),
        ],
      ),
      const SizedBox(height: 8),
      SliderTheme(
        data: SliderThemeData(
          activeTrackColor:   AppColors.emerald,
          inactiveTrackColor: elevated,
          thumbColor:         AppColors.emerald,
          overlayColor:       AppColors.emerald.withValues(alpha: 0.15),
          trackHeight: 6,
          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 10),
        ),
        child: Slider(
          value: _targetMoisture, min: 20, max: 100, divisions: 16,
          onChanged: (v) => setState(() => _targetMoisture = v),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('20%', style: TextStyle(color: textMut, fontSize: 10)),
            Text('100%', style: TextStyle(color: textMut, fontSize: 10)),
          ],
        ),
      ),
      const SizedBox(height: 8),
      Text(
        'Pump stops when soil reaches the target moisture, or the max duration elapses.',
        style: TextStyle(color: textMut.withValues(alpha: 0.6), fontSize: 11, height: 1.4),
      ),
      const SizedBox(height: 8),
    ];
  }

  InputDecoration _inputDeco({
    required String hint,
    required Color elevated,
    required Color border,
    required Color hi,
    required Color textMut,
    String? label,
    String? suffix,
  }) =>
      InputDecoration(
        hintText:    hint,
        labelText:   label,
        suffixText:  suffix,
        filled:      true,
        fillColor:   elevated,
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: border)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: hi, width: 1.5)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        hintStyle:  TextStyle(color: textMut),
        labelStyle: TextStyle(color: textMut, fontSize: 13),
      );
}

// ── Tappable display tile (used for time picker) ──────────────────────────────
class _TappableTile extends StatelessWidget {
  final IconData icon;
  final String label, value;
  final Color elevated, border, hi, textPri, textMut;
  final VoidCallback onTap;
  const _TappableTile({
    required this.icon, required this.label, required this.value,
    required this.elevated, required this.border, required this.hi,
    required this.textPri, required this.textMut, required this.onTap,
  });

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(
              horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: elevated,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: border),
          ),
          child: Row(
            children: [
              Icon(icon, color: hi, size: 16),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label,
                        style: TextStyle(
                            color: textMut, fontSize: 10)),
                    Text(value,
                        style: TextStyle(
                            color: textPri,
                            fontWeight: FontWeight.w800,
                            fontSize: 16)),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded,
                  color: textMut, size: 16),
            ],
          ),
        ),
      );
}

class _Label extends StatelessWidget {
  final String text;
  final Color textMut;
  const _Label({required this.text, required this.textMut});

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: TextStyle(
            color: textMut,
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.3),
      );
}
