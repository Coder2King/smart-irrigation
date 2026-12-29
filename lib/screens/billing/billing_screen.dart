import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../constants/app_constants.dart';
import '../../models/billing_daily_model.dart';
import '../../providers/billing_daily_provider.dart';
import '../../providers/billing_provider.dart';
import '../../providers/theme_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/billing_pdf.dart';
import '../billing_model.dart';

class BillingScreen extends ConsumerWidget {
  const BillingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = ref.watch(isDarkModeProvider);
    final billingAsync = ref.watch(billingProvider);
    final dailyAsync = ref.watch(billingDailyProvider);
    final textPri = isDark ? DarkColors.textPrimary : LightColors.textPrimary;
    final textMut = isDark ? DarkColors.textMuted : LightColors.textMuted;

    return SafeArea(
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Utility Billing',
                      style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: textPri, letterSpacing: -0.8)),
                  const SizedBox(height: 4),
                  Text('Daily and monthly water consumption and estimated costs.', style: TextStyle(color: textMut, fontSize: 13)),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: billingAsync.when(
              loading: () => const SizedBox(
                height: 300,
                child: Center(child: CircularProgressIndicator(color: AppColors.water)),
              ),
              error: (e, _) => Padding(
                padding: const EdgeInsets.all(24),
                child: Text('Failed to load billing data.', style: TextStyle(color: AppColors.critical)),
              ),
              data: (bills) => _BillingBody(
                bills: bills,
                dailyBills: dailyAsync.value ?? [],
                isDark: isDark,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BillingBody extends ConsumerWidget {
  final List<BillingModel> bills;
  final List<BillingDailyModel> dailyBills;
  final bool isDark;

  const _BillingBody({required this.bills, required this.dailyBills, required this.isDark});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textPri = isDark ? DarkColors.textPrimary : LightColors.textPrimary;
    final textMut = isDark ? DarkColors.textMuted : LightColors.textMuted;

    final totalCost = bills.fold(0.0, (s, b) => s + b.estimatedBill);
    final totalLiters = bills.fold(0.0, (s, b) => s + b.litersTotal);

    final currentMonth = DateFormat('yyyy-MM').format(DateTime.now());
    final allMonths = <String>{
      ...bills.map((b) => b.yearMonth),
      ...dailyBills.map((d) => d.yearMonth),
      currentMonth,
    }.toList()
      ..sort((a, b) => b.compareTo(a));

    final selectedMonth = ref.watch(selectedBillingMonthProvider);

    BillingModel? selectedSummary;
    for (final b in bills) {
      if (b.yearMonth == selectedMonth) {
        selectedSummary = b;
        break;
      }
    }

    final selectedDaily = dailyBills.where((d) => d.yearMonth == selectedMonth).toList()
      ..sort((a, b) => b.date.compareTo(a.date));

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 100),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Lifetime summary banner ─────────────────────────────────────
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppColors.water.withValues(alpha: 0.15),
                  AppColors.water.withValues(alpha: 0.04),
                ],
              ),
              borderRadius: BorderRadius.circular(32),
              border: Border.all(color: AppColors.water.withValues(alpha: 0.2)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.water_drop_rounded, color: AppColors.water, size: 16),
                    const SizedBox(width: 8),
                    Text(
                      'TARIFF: RM ${AppConstants.kWaterTariff.toStringAsFixed(2)} / m³',
                      style: const TextStyle(
                          color: AppColors.water, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('RM ${totalCost.toStringAsFixed(2)}',
                        style: TextStyle(
                            color: textPri,
                            fontSize: 32,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -1)),
                    const SizedBox(width: 10),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text('total to date', style: TextStyle(color: textMut, fontSize: 13)),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${(totalLiters / 1000).toStringAsFixed(3)} m³  ·  ${bills.length} month${bills.length == 1 ? '' : 's'} on record',
                  style: TextStyle(color: textMut, fontSize: 13),
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),

          // ── Month filter ─────────────────────────────────────────────────
          Text('FILTER BY MONTH',
              style: TextStyle(color: textMut, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
          const SizedBox(height: 12),
          SizedBox(
            height: 40,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: allMonths.length,
              itemBuilder: (context, i) {
                final month = allMonths[i];
                return _MonthChip(
                  yearMonth: month,
                  selected: month == selectedMonth,
                  isDark: isDark,
                );
              },
            ),
          ),
          const SizedBox(height: 20),

          // ── Selected month summary + download ───────────────────────────
          _SelectedMonthCard(
            yearMonth: selectedMonth,
            summary: selectedSummary,
            dailyEntries: selectedDaily,
            isDark: isDark,
          ),
          const SizedBox(height: 28),

          // ── Daily breakdown ──────────────────────────────────────────────
          Text('DAILY BREAKDOWN',
              style: TextStyle(color: textMut, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
          const SizedBox(height: 12),
          if (selectedDaily.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'No daily records for this month yet.',
                style: TextStyle(color: textMut, fontSize: 13),
              ),
            )
          else
            ...selectedDaily.map((d) => _DailyCard(day: d, isDark: isDark)),
        ],
      ),
    );
  }
}

class _MonthChip extends ConsumerWidget {
  final String yearMonth;
  final bool selected;
  final bool isDark;

  const _MonthChip({required this.yearMonth, required this.selected, required this.isDark});

  String get _label {
    final parts = yearMonth.split('-');
    final dt = DateTime(int.parse(parts[0]), int.parse(parts[1]));
    return DateFormat('MMM yyyy').format(dt);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final elevated = isDark ? DarkColors.surfaceElevated : LightColors.surfaceElevated;
    final textPri = isDark ? DarkColors.textPrimary : LightColors.textPrimary;

    return GestureDetector(
      onTap: () => ref.read(selectedBillingMonthProvider.notifier).state = yearMonth,
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: selected ? AppColors.water : elevated,
          borderRadius: BorderRadius.circular(100),
        ),
        child: Text(
          _label,
          style: TextStyle(
            color: selected ? Colors.white : textPri,
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}

class _SelectedMonthCard extends StatelessWidget {
  final String yearMonth;
  final BillingModel? summary;
  final List<BillingDailyModel> dailyEntries;
  final bool isDark;

  const _SelectedMonthCard({
    required this.yearMonth,
    required this.summary,
    required this.dailyEntries,
    required this.isDark,
  });

  String get _monthLabel {
    final parts = yearMonth.split('-');
    final dt = DateTime(int.parse(parts[0]), int.parse(parts[1]));
    return DateFormat('MMMM yyyy').format(dt);
  }

  @override
  Widget build(BuildContext context) {
    final surface = isDark ? DarkColors.surface : LightColors.surface;
    final border = isDark ? DarkColors.border : LightColors.border;
    final elevated = isDark ? DarkColors.surfaceElevated : LightColors.surfaceElevated;
    final textPri = isDark ? DarkColors.textPrimary : LightColors.textPrimary;
    final textMut = isDark ? DarkColors.textMuted : LightColors.textMuted;

    final isCurrentMonth = yearMonth == DateFormat('yyyy-MM').format(DateTime.now());

    final liters = summary?.litersTotal ?? dailyEntries.fold<double>(0.0, (s, d) => s + d.litersTotal);
    final cubic = summary?.cubicMeters ?? dailyEntries.fold<double>(0.0, (s, d) => s + d.cubicMeters);
    final cost = summary?.estimatedBill ?? dailyEntries.fold<double>(0.0, (s, d) => s + d.estimatedBill);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: border),
        boxShadow: isDark
            ? []
            : [BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(_monthLabel,
                          style: TextStyle(color: textPri, fontSize: 16, fontWeight: FontWeight.bold),
                          overflow: TextOverflow.ellipsis),
                    ),
                    if (isCurrentMonth) ...[
                      const SizedBox(width: 8),
                      const _LiveBadge(),
                    ],
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.water.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(100),
                ),
                child: Text('RM ${cost.toStringAsFixed(2)}',
                    style: const TextStyle(
                        color: AppColors.water, fontWeight: FontWeight.bold, fontSize: 14)),
              ),
            ],
          ),
          if (isCurrentMonth) ...[
            const SizedBox(height: 6),
            Text('Updated live as your system runs — download anytime for the latest total.',
                style: TextStyle(color: textMut, fontSize: 11)),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              _MetricTile(
                icon: Icons.water_drop_outlined,
                value: '${liters.toStringAsFixed(1)} L',
                label: 'Volume',
                elevated: elevated,
                textPri: textPri,
                textMut: textMut,
              ),
              const SizedBox(width: 12),
              _MetricTile(
                icon: Icons.straighten_rounded,
                value: '${cubic.toStringAsFixed(3)} m³',
                label: 'Cubic Meters',
                elevated: elevated,
                textPri: textPri,
                textMut: textMut,
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: _DownloadButton(
              yearMonth: yearMonth,
              summary: summary,
              dailyEntries: dailyEntries,
            ),
          ),
        ],
      ),
    );
  }
}

class _LiveBadge extends StatelessWidget {
  const _LiveBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.cyan.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(100),
      ),
      child: const Text('LIVE',
          style: TextStyle(color: AppColors.cyan, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1)),
    );
  }
}

class _DownloadButton extends ConsumerStatefulWidget {
  final String yearMonth;
  final BillingModel? summary;
  final List<BillingDailyModel> dailyEntries;

  const _DownloadButton({required this.yearMonth, required this.summary, required this.dailyEntries});

  @override
  ConsumerState<_DownloadButton> createState() => _DownloadButtonState();
}

class _DownloadButtonState extends ConsumerState<_DownloadButton> {
  bool _busy = false;

  Future<void> _handleTap() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await shareBillingPdf(
        yearMonth: widget.yearMonth,
        summary: widget.summary,
        dailyEntries: widget.dailyEntries,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to generate bill: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.water,
      borderRadius: BorderRadius.circular(100),
      child: InkWell(
        onTap: _handleTap,
        borderRadius: BorderRadius.circular(100),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Center(
            child: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.ios_share_rounded, size: 16, color: Colors.white),
                      SizedBox(width: 8),
                      Text('Download / Share Bill',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _DailyCard extends StatelessWidget {
  final BillingDailyModel day;
  final bool isDark;

  const _DailyCard({required this.day, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final surface = isDark ? DarkColors.surface : LightColors.surface;
    final border = isDark ? DarkColors.border : LightColors.border;
    final textPri = isDark ? DarkColors.textPrimary : LightColors.textPrimary;
    final textMut = isDark ? DarkColors.textMuted : LightColors.textMuted;

    final dt = DateTime.parse(day.date);
    final isToday = day.date == DateFormat('yyyy-MM-dd').format(DateTime.now());

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.water.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(DateFormat('d').format(dt),
                    style: const TextStyle(color: AppColors.water, fontWeight: FontWeight.w900, fontSize: 16)),
                Text(DateFormat('MMM').format(dt).toUpperCase(),
                    style: const TextStyle(color: AppColors.water, fontSize: 9, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isToday ? 'Today  ·  ${DateFormat('EEEE').format(dt)}' : DateFormat('EEEE').format(dt),
                  style: TextStyle(color: textPri, fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const SizedBox(height: 2),
                Text('${day.litersTotal.toStringAsFixed(1)} L  ·  ${day.cubicMeters.toStringAsFixed(3)} m³',
                    style: TextStyle(color: textMut, fontSize: 12)),
              ],
            ),
          ),
          Text('RM ${day.estimatedBill.toStringAsFixed(2)}',
              style: const TextStyle(color: AppColors.water, fontWeight: FontWeight.bold, fontSize: 14)),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final Color elevated;
  final Color textPri;
  final Color textMut;

  const _MetricTile({
    required this.icon,
    required this.value,
    required this.label,
    required this.elevated,
    required this.textPri,
    required this.textMut,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: elevated,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Icon(icon, color: AppColors.water, size: 18),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value,
                    style: TextStyle(color: textPri, fontWeight: FontWeight.bold, fontSize: 13)),
                Text(label, style: TextStyle(color: textMut, fontSize: 10)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
