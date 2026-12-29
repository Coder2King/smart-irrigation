import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../models/plant_profile.dart';
import '../../providers/plant_provider.dart';
import '../../providers/theme_provider.dart';
import '../../providers/zone_provider.dart';
import '../../theme/app_theme.dart';
import '../history/watering_history_screen.dart';

class PlantProfilesScreen extends ConsumerWidget {
  const PlantProfilesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark      = ref.watch(isDarkModeProvider);
    final plantsAsync = ref.watch(plantProvider);
    final zoneCountAsync  = ref.watch(zoneCountProvider);
    final assignAsync = ref.watch(zoneAssignmentsProvider);

    final textPri  = isDark ? DarkColors.textPrimary : LightColors.textPrimary;
    final textMut  = isDark ? DarkColors.textMuted   : LightColors.textMuted;

    final plants    = plantsAsync.value ?? PlantDefaults.presets;
    final zoneCount = zoneCountAsync.value ?? 1;
    final assigns   = assignAsync.value ?? {};

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            // ── Compact header ─────────────────────────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Plant Manager',
                        style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            color: textPri,
                            letterSpacing: -0.8)),
                    const SizedBox(height: 4),
                    Text('Configure irrigation profiles and zone assignments.',
                        style: TextStyle(color: textMut, fontSize: 13)),
                  ],
                ),
              ),
            ),

            // ── Watering history entry point ───────────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                child: _WateringHistoryTile(isDark: isDark),
              ),
            ),

            // ── Zone Configuration ─────────────────────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
                child: _ZoneConfigSection(
                  zoneCount: zoneCount,
                  assigns: assigns,
                  plants: plants,
                  isDark: isDark,
                  // Context is from PlantProfilesScreen — correct level for showModalBottomSheet
                  onZoneTap: (zoneIndex) => _showZonePickerSheet(context, ref, zoneIndex, plants, isDark),
                ),
              ),
            ),

            // ── System defaults ────────────────────────────────────────
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
            _SectionHeader(label: 'SYSTEM DEFAULTS', icon: Icons.lock_rounded, isDark: isDark),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (ctx, i) {
                    final defs = plants.where((p) => p.isDefault).toList();
                    return _PlantCard(plant: defs[i], isDark: isDark);
                  },
                  childCount: plants.where((p) => p.isDefault).length,
                ),
              ),
            ),

            // ── Custom plants ──────────────────────────────────────────
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
            _SectionHeader(label: 'MY PLANTS', icon: Icons.local_florist_rounded, isDark: isDark),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 120),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (ctx, i) {
                    final customs = plants.where((p) => !p.isDefault).toList();
                    if (customs.isEmpty) return _EmptyCustomState(isDark: isDark);
                    return _PlantCard(plant: customs[i], isDark: isDark, canDelete: true);
                  },
                  childCount: () {
                    final c = plants.where((p) => !p.isDefault).length;
                    return c == 0 ? 1 : c;
                  }(),
                ),
              ),
            ),
          ],
        ),
      ),
      // SafeArea keeps the FAB clear of the iOS/web home-indicator inset, and
      // the extra 80px padding clears the floating pill nav bar in
      // MainScaffold (68px height + 12px margin) on top of that.
      floatingActionButton: SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 80),
          child: FloatingActionButton.extended(
            onPressed: () => _showAddPlantSheet(context, ref, isDark),
            backgroundColor: isDark ? DarkColors.highlight : LightColors.highlight,
            foregroundColor: Colors.white,
            elevation: 8,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add Plant', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ),
      ),
    );
  }

  void _showAddPlantSheet(BuildContext context, WidgetRef ref, bool isDark) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddPlantSheet(isDark: isDark),
    );
  }

  // Called from _ZoneConfigSection via callback — uses THIS widget's context,
  // which reliably has navigator access on web and desktop.
  void _showZonePickerSheet(
    BuildContext context, WidgetRef ref,
    int zoneIndex, List<PlantProfile> plants, bool isDark,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ZonePickerSheet(
        zoneIndex: zoneIndex,
        plants: plants,
        isDark: isDark,
      ),
    );
  }
}

// ── Watering history entry tile ─────────────────────────────────────────────────
class _WateringHistoryTile extends StatelessWidget {
  final bool isDark;
  const _WateringHistoryTile({required this.isDark});

  @override
  Widget build(BuildContext context) {
    final surface = isDark ? DarkColors.surface : LightColors.surface;
    final border  = isDark ? DarkColors.border  : LightColors.border;
    final textPri = isDark ? DarkColors.textPrimary : LightColors.textPrimary;
    final textMut = isDark ? DarkColors.textMuted   : LightColors.textMuted;
    final hi      = isDark ? DarkColors.highlight   : LightColors.highlight;

    return GestureDetector(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => const WateringHistoryScreen(),
      )),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: border),
          boxShadow: isDark
              ? []
              : [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 12, offset: const Offset(0, 4))],
        ),
        child: Row(
          children: [
            Container(
              width: 44, height: 44,
              decoration: BoxDecoration(
                color: hi.withValues(alpha: isDark ? 0.15 : 0.1),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(Icons.history_rounded, color: hi, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Watering History',
                      style: TextStyle(color: textPri, fontSize: 15, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text('View past sessions and export reports',
                      style: TextStyle(color: textMut, fontSize: 12)),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: textMut),
          ],
        ),
      ),
    );
  }
}

// ── Zone configuration section ────────────────────────────────────────────────
class _ZoneConfigSection extends ConsumerWidget {
  final int zoneCount;
  final Map<int, String> assigns;
  final List<PlantProfile> plants;
  final bool isDark;
  final void Function(int zoneIndex) onZoneTap;
  const _ZoneConfigSection({
    required this.zoneCount, required this.assigns,
    required this.plants, required this.isDark,
    required this.onZoneTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surface  = isDark ? DarkColors.surface     : LightColors.surface;
    final border   = isDark ? DarkColors.border      : LightColors.border;
    final elevated = isDark ? DarkColors.surfaceElevated : LightColors.surfaceElevated;
    final textPri  = isDark ? DarkColors.textPrimary : LightColors.textPrimary;
    final hi       = isDark ? DarkColors.highlight   : LightColors.highlight;

    return Container(
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: border),
        boxShadow: isDark
            ? []
            : [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 12)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header row with zone count stepper ────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 12, 8),
            child: Row(
              children: [
                Icon(Icons.water_drop_rounded, size: 16, color: hi),
                const SizedBox(width: 8),
                Text('Zone Configuration',
                    style: TextStyle(color: textPri, fontWeight: FontWeight.w700, fontSize: 15)),
                const Spacer(),
                // Zone count stepper
                Container(
                  decoration: BoxDecoration(color: elevated, borderRadius: BorderRadius.circular(12)),
                  child: Row(
                    children: [
                      _StepperBtn(
                        icon: Icons.remove_rounded,
                        onTap: zoneCount > 1
                            ? () => ref.read(zoneConfigProvider.notifier).setZoneCount(zoneCount - 1)
                            : null,
                        isDark: isDark,
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text('$zoneCount zones',
                            style: TextStyle(color: textPri, fontWeight: FontWeight.w700, fontSize: 13)),
                      ),
                      _StepperBtn(
                        icon: Icons.add_rounded,
                        onTap: zoneCount < 2
                            ? () => ref.read(zoneConfigProvider.notifier).setZoneCount(zoneCount + 1)
                            : null,
                        isDark: isDark,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Divider(color: border, height: 1),

          // ── Zone assignment rows ───────────────────────────────────────
          for (int z = 0; z < zoneCount; z++) ...[
            _ZoneAssignRow(
              zoneIndex: z,
              assignedPlantId: assigns[z],
              plants: plants,
              isDark: isDark,
              onTap: () => onZoneTap(z),
            ),
            if (z < zoneCount - 1) Divider(color: border, height: 1),
          ],
          const SizedBox(height: 8),
        ],
      ),
    );
  }

}

class _StepperBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final bool isDark;
  const _StepperBtn({required this.icon, this.onTap, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final mut = isDark ? DarkColors.textMuted : LightColors.textMuted;
    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Icon(icon, size: 16, color: onTap != null ? mut : mut.withValues(alpha: 0.3)),
      ),
    );
  }
}

class _ZoneAssignRow extends StatelessWidget {
  final int zoneIndex;
  final String? assignedPlantId;
  final List<PlantProfile> plants;
  final bool isDark;
  final VoidCallback onTap;
  const _ZoneAssignRow({
    required this.zoneIndex, this.assignedPlantId,
    required this.plants, required this.isDark, required this.onTap,
  });

  PlantProfile? get _assigned {
    if (assignedPlantId == null) return null;
    try {
      return plants.firstWhere((p) => p.id == assignedPlantId);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final textPri    = isDark ? DarkColors.textPrimary : LightColors.textPrimary;
    final textMut    = isDark ? DarkColors.textMuted   : LightColors.textMuted;
    final hi         = isDark ? DarkColors.highlight   : LightColors.highlight;
    final plant      = _assigned;
    final plantColor = plant?.plantType.color ?? hi;
    final plantEmoji = plant?.plantType.emoji ?? '🪴';
    final plantName  = plant?.name ?? 'Tap to assign a plant';

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque, // ensures whole row is tappable
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 16, 14),
        child: Row(
          children: [
            Container(
              width: 40, height: 40,
              decoration: BoxDecoration(
                color: plantColor.withValues(alpha: isDark ? 0.15 : 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: plantColor.withValues(alpha: 0.3)),
              ),
              child: Center(child: Text(plantEmoji, style: const TextStyle(fontSize: 20))),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Zone ${zoneIndex + 1}',
                      style: TextStyle(color: textMut, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8)),
                  Text(plantName,
                      style: TextStyle(
                          color: plant != null ? textPri : textMut,
                          fontSize: 14,
                          fontWeight: plant != null ? FontWeight.w600 : FontWeight.w400),
                      overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            Icon(Icons.swap_horiz_rounded, color: hi, size: 20),
          ],
        ),
      ),
    );
  }
}

// ── Zone plant picker bottom sheet ────────────────────────────────────────────
class _ZonePickerSheet extends ConsumerWidget {
  final int zoneIndex;
  final List<PlantProfile> plants;
  final bool isDark;
  const _ZonePickerSheet({required this.zoneIndex, required this.plants, required this.isDark});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surface  = isDark ? DarkColors.surface     : LightColors.surface;
    final border   = isDark ? DarkColors.border      : LightColors.border;
    final textPri  = isDark ? DarkColors.textPrimary : LightColors.textPrimary;
    final textMut  = isDark ? DarkColors.textMuted   : LightColors.textMuted;

    return Container(
      decoration: BoxDecoration(
        color: surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      ),
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Handle
          Center(
            child: Container(
                width: 40, height: 4,
                decoration: BoxDecoration(color: border, borderRadius: BorderRadius.circular(2))),
          ),
          const SizedBox(height: 20),
          Text('Assign to Zone ${zoneIndex + 1}',
              style: TextStyle(color: textPri, fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
          const SizedBox(height: 4),
          Text('Select which plant profile governs this irrigation zone.',
              style: TextStyle(color: textMut, fontSize: 13)),
          const SizedBox(height: 16),
          ...plants.map((plant) {
            final plantColor = plant.plantType.color;
            return ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 0, vertical: 4),
              leading: Container(
                width: 48, height: 48,
                decoration: BoxDecoration(
                  color: plantColor.withValues(alpha: isDark ? 0.15 : 0.1),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: plantColor.withValues(alpha: 0.3)),
                ),
                child: Center(child: Text(plant.plantType.emoji, style: const TextStyle(fontSize: 22))),
              ),
              title: Text(plant.name,
                  style: TextStyle(color: textPri, fontWeight: FontWeight.w600, fontSize: 15)),
              subtitle: Text(
                '${plant.plantType.label}'
                '${plant.isDefault ? ' · System default' : ' · Custom'}'
                ' · Min ${plant.minMoisture.toInt()}% → Target ${plant.targetMoisture.toInt()}%',
                style: TextStyle(color: textMut, fontSize: 11),
              ),
              onTap: () async {
                // Await the write so it hits Firebase before we close.
                await ref
                    .read(zoneConfigProvider.notifier)
                    .assignPlantToZone(zoneIndex, plant.id);
                if (context.mounted) Navigator.pop(context);
              },
            );
          }),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

// ── Section header ────────────────────────────────────────────────────────────
class _SectionHeader extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isDark;
  const _SectionHeader({required this.label, required this.icon, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final textMut = isDark ? DarkColors.textMuted : LightColors.textMuted;
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Row(
          children: [
            Icon(icon, size: 12, color: textMut),
            const SizedBox(width: 6),
            Text(label,
                style: TextStyle(
                    color: textMut, fontSize: 11,
                    fontWeight: FontWeight.w800, letterSpacing: 1.2)),
          ],
        ),
      ),
    );
  }
}

class _EmptyCustomState extends StatelessWidget {
  final bool isDark;
  const _EmptyCustomState({required this.isDark});

  @override
  Widget build(BuildContext context) {
    final textMut = isDark ? DarkColors.textMuted : LightColors.textMuted;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          SvgPicture.asset('assets/images/empty_sprout.svg', width: 100, height: 100),
          const SizedBox(height: 12),
          Text('No custom plants yet',
              style: TextStyle(color: textMut, fontSize: 14, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text('Tap "Add Plant" to configure a new irrigation profile.',
              textAlign: TextAlign.center,
              style: TextStyle(color: textMut.withValues(alpha: 0.6), fontSize: 12)),
        ],
      ),
    );
  }
}

// ── Individual plant card ─────────────────────────────────────────────────────
class _PlantCard extends ConsumerWidget {
  final PlantProfile plant;
  final bool isDark;
  final bool canDelete;
  const _PlantCard({required this.plant, required this.isDark, this.canDelete = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surface    = isDark ? DarkColors.surface     : LightColors.surface;
    final border     = isDark ? DarkColors.border      : LightColors.border;
    final elevated   = isDark ? DarkColors.surfaceElevated : LightColors.surfaceElevated;
    final textPri    = isDark ? DarkColors.textPrimary : LightColors.textPrimary;
    final textMut    = isDark ? DarkColors.textMuted   : LightColors.textMuted;
    final plantColor = plant.plantType.color;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: border),
        boxShadow: isDark
            ? []
            : [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 12, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Plant icon
                Container(
                  width: 52, height: 52,
                  decoration: BoxDecoration(
                    color: plantColor.withValues(alpha: isDark ? 0.18 : 0.12),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: plantColor.withValues(alpha: 0.3)),
                  ),
                  child: Center(child: Text(plant.plantType.emoji, style: const TextStyle(fontSize: 26))),
                ),
                const SizedBox(width: 14),
                // Plant info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(plant.name,
                                style: TextStyle(color: textPri, fontSize: 15,
                                    fontWeight: FontWeight.w700, letterSpacing: -0.2)),
                          ),
                          if (plant.isDefault)
                            _MiniTag(label: 'SYSTEM', color: plantColor),
                          if (canDelete)
                            GestureDetector(
                              onTap: () => _confirmDelete(context, ref),
                              child: Padding(
                                padding: const EdgeInsets.all(4),
                                child: Icon(Icons.delete_outline_rounded,
                                    color: AppColors.critical, size: 18),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        children: [
                          _MiniTag(label: plant.plantType.label, color: plantColor),
                          _MiniTag(label: 'Zone ${plant.zoneIndex + 1}', color: AppColors.water),
                        ],
                      ),
                      if (plant.notes != null && plant.notes!.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(plant.notes!,
                            style: TextStyle(color: textMut, fontSize: 12, height: 1.4)),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Moisture range bar
          Container(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
            child: _MoistureBar(
              min: plant.minMoisture,
              target: plant.targetMoisture,
              color: plantColor,
              elevated: elevated,
              textMut: textMut,
            ),
          ),
        ],
      ),
    );
  }

  void _confirmDelete(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Remove Plant?'),
        content: Text('Delete "${plant.name}" from your profiles?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              ref.read(plantActionProvider.notifier).deletePlant(plant.id);
            },
            child: const Text('Delete', style: TextStyle(color: AppColors.critical)),
          ),
        ],
      ),
    );
  }
}

class _MiniTag extends StatelessWidget {
  final String label;
  final Color color;
  const _MiniTag({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(label, style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w700)),
    );
  }
}

class _MoistureBar extends StatelessWidget {
  final double min, target;
  final Color color, elevated, textMut;
  const _MoistureBar({
    required this.min, required this.target,
    required this.color, required this.elevated, required this.textMut,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('MOISTURE RANGE',
            style: TextStyle(color: textMut, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 0.8)),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: Stack(
                  children: [
                    Container(height: 6, color: elevated),
                    FractionallySizedBox(
                      widthFactor: target / 100,
                      child: Container(height: 6, color: color.withValues(alpha: 0.18)),
                    ),
                    FractionallySizedBox(
                      widthFactor: (target - min) / 100,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: 1,
                          child: Container(
                            height: 6,
                            margin: EdgeInsets.only(left: MediaQuery.of(context).size.width * min / 100 * 0.5),
                            color: color.withValues(alpha: 0.55),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text('${min.toInt()}%', style: TextStyle(color: textMut, fontSize: 11, fontWeight: FontWeight.w600)),
            Text(' → ', style: TextStyle(color: textMut.withValues(alpha: 0.4), fontSize: 11)),
            Text('${target.toInt()}%', style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w800)),
          ],
        ),
      ],
    );
  }
}

// ── Add Plant bottom sheet ────────────────────────────────────────────────────
class _AddPlantSheet extends ConsumerStatefulWidget {
  final bool isDark;
  const _AddPlantSheet({required this.isDark});

  @override
  ConsumerState<_AddPlantSheet> createState() => _AddPlantSheetState();
}

class _AddPlantSheetState extends ConsumerState<_AddPlantSheet> {
  final _nameCtrl     = TextEditingController();
  PlantType _type     = PlantType.custom;
  int _zone           = 0;
  double _min         = 40;
  double _target      = 60;
  bool _saving        = false;

  @override
  void initState() {
    super.initState();
    _min    = _type.defaultMinMoisture;
    _target = _type.defaultTargetMoisture;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  void _onTypeChanged(PlantType t) {
    setState(() {
      _type   = t;
      _min    = t.defaultMinMoisture;
      _target = t.defaultTargetMoisture;
      if (_nameCtrl.text.isEmpty || _nameCtrl.text == _type.label) {
        _nameCtrl.text = t.label;
      }
    });
  }

  Future<void> _save() async {
    if (_nameCtrl.text.trim().isEmpty) return;
    setState(() => _saving = true);

    // Build the profile without a local ID — Firebase will assign the real key.
    final profile = PlantProfile(
      id: '',  // placeholder; real ID comes back from Firebase
      name: _nameCtrl.text.trim(),
      plantType: _type,
      zoneIndex: _zone,
      minMoisture: _min,
      targetMoisture: _target,
    );

    // addPlant returns the Firebase push key on success, null on error.
    final firebaseKey = await ref.read(plantActionProvider.notifier).addPlant(profile);
    if (mounted) {
      setState(() => _saving = false);
      if (firebaseKey != null) {
        // Use the actual Firebase key so the dashboard can look the plant up.
        await ref
            .read(zoneConfigProvider.notifier)
            .assignPlantToZone(_zone, firebaseKey);
        if (mounted) Navigator.pop(context);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Save failed — check your connection.'),
              backgroundColor: AppColors.critical),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark   = widget.isDark;
    final surface  = isDark ? DarkColors.surface     : LightColors.surface;
    final elevated = isDark ? DarkColors.surfaceElevated : LightColors.surfaceElevated;
    final border   = isDark ? DarkColors.border      : LightColors.border;
    final textPri  = isDark ? DarkColors.textPrimary : LightColors.textPrimary;
    final textMut  = isDark ? DarkColors.textMuted   : LightColors.textMuted;
    final hi       = isDark ? DarkColors.highlight   : LightColors.highlight;

    return Container(
      decoration: BoxDecoration(
        color: surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      ),
      padding: EdgeInsets.fromLTRB(24, 16, 24, MediaQuery.of(context).viewInsets.bottom + 32),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                  width: 40, height: 4,
                  decoration: BoxDecoration(color: border, borderRadius: BorderRadius.circular(2))),
            ),
            const SizedBox(height: 20),
            Text('Add New Plant',
                style: TextStyle(color: textPri, fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
            const SizedBox(height: 4),
            Text('Define a custom irrigation algorithm for your plant.',
                style: TextStyle(color: textMut, fontSize: 13)),
            const SizedBox(height: 24),

            // Name
            _Label('PLANT NAME', textMut),
            const SizedBox(height: 8),
            TextField(
              controller: _nameCtrl,
              style: TextStyle(color: textPri),
              decoration: InputDecoration(hintText: 'e.g. Cherry Tomatoes', hintStyle: TextStyle(color: textMut)),
            ),
            const SizedBox(height: 22),

            // Plant type grid
            _Label('PLANT TYPE', textMut),
            const SizedBox(height: 10),
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 3,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.65,
              children: PlantType.values.map((t) {
                final sel = _type == t;
                return GestureDetector(
                  onTap: () => _onTypeChanged(t),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    decoration: BoxDecoration(
                      color: sel ? t.color.withValues(alpha: isDark ? 0.2 : 0.12) : elevated,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: sel ? t.color : border, width: sel ? 1.5 : 1),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(t.emoji, style: const TextStyle(fontSize: 20)),
                        const SizedBox(height: 3),
                        Text(t.label,
                            style: TextStyle(
                                color: sel ? t.color : textMut,
                                fontSize: 11, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 22),

            // Zone selector
            _Label('IRRIGATION ZONE', textMut),
            const SizedBox(height: 10),
            Consumer(builder: (ctx, ref, child) {
              final count = ref.watch(zoneCountProvider).value ?? 1;
              return Row(
                children: List.generate(count, (z) {
                  final sel = _zone == z;
                  return Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _zone = z),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        margin: EdgeInsets.only(right: z < count - 1 ? 8 : 0),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        decoration: BoxDecoration(
                          color: sel ? hi.withValues(alpha: isDark ? 0.18 : 0.1) : elevated,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: sel ? hi : border, width: sel ? 1.5 : 1),
                        ),
                        child: Column(
                          children: [
                            Icon(Icons.water_drop_rounded, color: sel ? hi : textMut, size: 16),
                            const SizedBox(height: 4),
                            Text('Zone ${z + 1}',
                                style: TextStyle(
                                    color: sel ? hi : textMut,
                                    fontWeight: FontWeight.w700, fontSize: 13)),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              );
            }),
            const SizedBox(height: 22),

            // Min moisture
            _Label('TRIGGER BELOW (MIN %)', textMut),
            const SizedBox(height: 4),
            Text('Irrigation starts when moisture drops below this.', style: TextStyle(color: textMut, fontSize: 12)),
            _Slider(value: _min, min: 10, max: 75, color: AppColors.warning, textPri: textPri,
                onChanged: (v) => setState(() { _min = v; if (_target <= v + 5) _target = v + 5; })),
            const SizedBox(height: 18),

            // Target moisture
            _Label('STOP AT (TARGET %)', textMut),
            const SizedBox(height: 4),
            Text('Irrigation stops once this level is reached.', style: TextStyle(color: textMut, fontSize: 12)),
            _Slider(value: _target, min: _min + 5, max: 95, color: hi, textPri: textPri,
                onChanged: (v) => setState(() => _target = v)),
            const SizedBox(height: 10),

            // Care note
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _type.color.withValues(alpha: isDark ? 0.12 : 0.07),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _type.color.withValues(alpha: 0.2)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_type.emoji, style: const TextStyle(fontSize: 16)),
                  const SizedBox(width: 10),
                  Expanded(child: Text(_type.careNote,
                      style: TextStyle(color: textMut, fontSize: 12, height: 1.5))),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Save button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(width: 20, height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Save Profile'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  final String text;
  final Color color;
  const _Label(this.text, this.color);
  @override
  Widget build(BuildContext context) => Text(text,
      style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1));
}

class _Slider extends StatelessWidget {
  final double value, min, max;
  final Color color, textPri;
  final ValueChanged<double> onChanged;
  const _Slider({required this.value, required this.min, required this.max,
      required this.color, required this.textPri, required this.onChanged});

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: color, thumbColor: color,
                inactiveTrackColor: color.withValues(alpha: 0.2),
                overlayColor: color.withValues(alpha: 0.12),
                trackHeight: 4,
              ),
              child: Slider(
                value: value.clamp(min, max), min: min, max: max,
                divisions: ((max - min) / 5).round(),
                onChanged: onChanged,
              ),
            ),
          ),
          Container(
            width: 52, height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
            child: Text('${value.toInt()}%',
                style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 14)),
          ),
        ],
      );
}
