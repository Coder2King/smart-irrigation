import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:smart_irrigation/models/plant_profile.dart';
import 'package:smart_irrigation/providers/device_provider.dart';
import 'package:smart_irrigation/providers/onboarding_provider.dart';
import 'package:smart_irrigation/providers/theme_provider.dart';
import 'package:smart_irrigation/screens/device/device_pairing_screen.dart';
import 'package:smart_irrigation/theme/app_theme.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _pageController = PageController();
  int _currentPage = 0;

  // Step 1 state
  final _deviceNameCtrl = TextEditingController(text: 'My Greenhouse');

  // Step 2 state
  int _zoneCount = 1;
  late Map<int, String> _zoneAssignments;

  // Step 3 state
  bool _saving = false;
  String? _saveError;

  @override
  void initState() {
    super.initState();
    _zoneAssignments = {0: 'sys_mint'};
  }

  @override
  void dispose() {
    _pageController.dispose();
    _deviceNameCtrl.dispose();
    super.dispose();
  }

  void _nextPage() {
    _pageController.nextPage(duration: const Duration(milliseconds: 350), curve: Curves.easeInOut);
    setState(() => _currentPage++);
  }

  void _prevPage() {
    _pageController.previousPage(duration: const Duration(milliseconds: 350), curve: Curves.easeInOut);
    setState(() => _currentPage--);
  }

  void _onZoneCountChanged(int count) {
    setState(() {
      _zoneCount = count;
      // Remove assignments for zones that no longer exist
      _zoneAssignments = Map.fromEntries(
        _zoneAssignments.entries.where((e) => e.key < count),
      );
      // Fill missing zones with defaults
      final defaults = PlantDefaults.presets;
      for (int i = 0; i < count; i++) {
        if (!_zoneAssignments.containsKey(i)) {
          _zoneAssignments[i] = defaults[i % defaults.length].id;
        }
      }
    });
  }

  Future<void> _complete() async {
    setState(() { _saving = true; _saveError = null; });
    try {
      await ref.read(onboardingNotifierProvider.notifier).completeOnboarding(
        deviceName: _deviceNameCtrl.text.trim().isEmpty ? 'My Greenhouse' : _deviceNameCtrl.text.trim(),
        zoneCount: _zoneCount,
        zoneAssignments: _zoneAssignments,
      );
      if (mounted) context.go('/dashboard');
    } catch (e) {
      if (mounted) setState(() { _saveError = 'Failed to save. Please check your connection.'; _saving = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark  = ref.watch(isDarkModeProvider);
    final bg      = isDark ? DarkColors.background : LightColors.background;
    final hi      = isDark ? DarkColors.highlight  : LightColors.highlight;
    final textMut = isDark ? DarkColors.textMuted  : LightColors.textMuted;

    return Scaffold(
      backgroundColor: bg,
      body: Stack(
        children: [
          // Glow decoration
          Positioned(
            top: -100, right: -100,
            child: Container(
              width: 320, height: 320,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [
                  hi.withValues(alpha: isDark ? 0.09 : 0.10),
                  hi.withValues(alpha: 0),
                ]),
              ),
            ),
          ),

          SafeArea(
            child: Column(
              children: [
                // Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
                  child: Row(
                    children: [
                      Container(
                        width: 32, height: 32,
                        decoration: BoxDecoration(
                          color: hi.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(Icons.eco_rounded, color: hi, size: 18),
                      ),
                      const SizedBox(width: 10),
                      Text('Setup', style: TextStyle(color: textMut, fontSize: 15, fontWeight: FontWeight.w600)),
                      const Spacer(),
                      // Step indicator
                      _StepDots(current: _currentPage, total: 3, hi: hi, textMut: textMut),
                    ],
                  ),
                ),

                const SizedBox(height: 8),

                // Pages
                Expanded(
                  child: PageView(
                    controller: _pageController,
                    physics: const NeverScrollableScrollPhysics(),
                    children: [
                      _DeviceSetupPage(
                        isDark: isDark, hi: hi,
                        deviceNameCtrl: _deviceNameCtrl,
                        onNext: _nextPage,
                      ),
                      _ZoneSetupPage(
                        isDark: isDark, hi: hi,
                        zoneCount: _zoneCount,
                        zoneAssignments: _zoneAssignments,
                        onZoneCountChanged: _onZoneCountChanged,
                        onAssignmentChanged: (zone, plantId) =>
                          setState(() => _zoneAssignments[zone] = plantId),
                        onNext: _nextPage,
                        onBack: _prevPage,
                      ),
                      _CompletePage(
                        isDark: isDark, hi: hi,
                        deviceName: _deviceNameCtrl.text.trim().isEmpty
                          ? 'My Greenhouse' : _deviceNameCtrl.text.trim(),
                        zoneCount: _zoneCount,
                        zoneAssignments: _zoneAssignments,
                        saving: _saving,
                        error: _saveError,
                        onBack: _prevPage,
                        onComplete: _complete,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Step dots ─────────────────────────────────────────────────────────────────
class _StepDots extends StatelessWidget {
  final int current, total;
  final Color hi, textMut;
  const _StepDots({required this.current, required this.total, required this.hi, required this.textMut});

  @override
  Widget build(BuildContext context) => Row(
    children: List.generate(total, (i) => AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      margin: const EdgeInsets.only(left: 6),
      width: i == current ? 20 : 6,
      height: 6,
      decoration: BoxDecoration(
        color: i == current ? hi : textMut.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(3),
      ),
    )),
  );
}

// ── Page 1: Device Setup ──────────────────────────────────────────────────────
class _DeviceSetupPage extends ConsumerWidget {
  final bool isDark;
  final Color hi;
  final TextEditingController deviceNameCtrl;
  final VoidCallback onNext;

  const _DeviceSetupPage({
    required this.isDark, required this.hi,
    required this.deviceNameCtrl, required this.onNext,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surface  = isDark ? DarkColors.surface         : LightColors.surface;
    final border   = isDark ? DarkColors.border          : LightColors.border;
    final elevated = isDark ? DarkColors.surfaceElevated : LightColors.surfaceElevated;
    final textPri  = isDark ? DarkColors.textPrimary     : LightColors.textPrimary;
    final textMut  = isDark ? DarkColors.textMuted       : LightColors.textMuted;

    final pairing = ref.watch(devicePairingProvider);
    final isPaired = pairing.status == PairingStatus.paired;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 40),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 56, height: 56,
              decoration: BoxDecoration(
                color: (isPaired ? AppColors.emerald : hi).withValues(alpha: isDark ? 0.15 : 0.10),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: (isPaired ? AppColors.emerald : hi).withValues(alpha: 0.25)),
              ),
              child: Icon(
                isPaired ? Icons.link_rounded : Icons.developer_board_rounded,
                color: isPaired ? AppColors.emerald : hi, size: 28),
            ),
            const SizedBox(height: 16),
            Text('Connect Your Device',
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: textPri, letterSpacing: -0.6)),
            const SizedBox(height: 6),
            Text('Name your device and link it to your account\nusing a secure pairing code.',
              style: TextStyle(color: textMut, fontSize: 14, height: 1.5)),
            const SizedBox(height: 28),

            // Device name field
            Text('Device name', style: TextStyle(color: textMut, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.5)),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: border),
              ),
              child: TextField(
                controller: deviceNameCtrl,
                style: TextStyle(color: textPri, fontSize: 15),
                decoration: InputDecoration(
                  hintText: 'e.g. My Greenhouse',
                  hintStyle: TextStyle(color: textMut.withValues(alpha: 0.5)),
                  prefixIcon: Icon(Icons.label_outline_rounded, color: textMut, size: 20),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Link device card
            GestureDetector(
              onTap: isPaired ? null : () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => DevicePairingScreen(
                    deviceName: deviceNameCtrl.text.trim().isEmpty
                      ? 'My Greenhouse' : deviceNameCtrl.text.trim(),
                    onSkip: () => Navigator.of(context).pop(),
                  ),
                ),
              ),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: isPaired
                    ? AppColors.emerald.withValues(alpha: isDark ? 0.12 : 0.07)
                    : elevated,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isPaired
                      ? AppColors.emerald.withValues(alpha: 0.4)
                      : hi.withValues(alpha: 0.25),
                    width: isPaired ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44, height: 44,
                      decoration: BoxDecoration(
                        color: (isPaired ? AppColors.emerald : hi).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        isPaired ? Icons.check_circle_rounded : Icons.qr_code_2_rounded,
                        color: isPaired ? AppColors.emerald : hi, size: 22),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isPaired ? 'Device linked!' : 'Link your device',
                            style: TextStyle(
                              color: isPaired ? AppColors.emerald : textPri,
                              fontWeight: FontWeight.w700, fontSize: 14)),
                          const SizedBox(height: 2),
                          Text(
                            isPaired
                              ? '"${pairing.deviceName}" is connected to your account.'
                              : 'Get a pairing code to connect your ESP32.',
                            style: TextStyle(color: textMut, fontSize: 12)),
                        ],
                      ),
                    ),
                    if (!isPaired)
                      Icon(Icons.chevron_right_rounded, color: textMut, size: 20),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 12),
            Center(
              child: Text(
                isPaired ? '' : 'You can also do this later from Settings.',
                style: TextStyle(color: textMut.withValues(alpha: 0.6), fontSize: 12),
              ),
            ),

            const SizedBox(height: 32),

            SizedBox(
              width: double.infinity, height: 52,
              child: ElevatedButton(
                onPressed: onNext,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: const [
                    Text('Next'),
                    SizedBox(width: 8),
                    Icon(Icons.arrow_forward_rounded, size: 18),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Page 2: Zone & Plant Setup ────────────────────────────────────────────────
class _ZoneSetupPage extends StatelessWidget {
  final bool isDark;
  final Color hi;
  final int zoneCount;
  final Map<int, String> zoneAssignments;
  final ValueChanged<int> onZoneCountChanged;
  final void Function(int zone, String plantId) onAssignmentChanged;
  final VoidCallback onNext, onBack;

  const _ZoneSetupPage({
    required this.isDark, required this.hi,
    required this.zoneCount, required this.zoneAssignments,
    required this.onZoneCountChanged, required this.onAssignmentChanged,
    required this.onNext, required this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    final surface  = isDark ? DarkColors.surface         : LightColors.surface;
    final border   = isDark ? DarkColors.border          : LightColors.border;
    final elevated = isDark ? DarkColors.surfaceElevated : LightColors.surfaceElevated;
    final textPri  = isDark ? DarkColors.textPrimary     : LightColors.textPrimary;
    final textMut  = isDark ? DarkColors.textMuted       : LightColors.textMuted;

    final allPlants = PlantDefaults.presets;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 40),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 56, height: 56,
              decoration: BoxDecoration(
                color: hi.withValues(alpha: isDark ? 0.15 : 0.10),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: hi.withValues(alpha: 0.25)),
              ),
              child: Icon(Icons.grid_view_rounded, color: hi, size: 28),
            ),
            const SizedBox(height: 16),
            Text('Set Up Your Zones',
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: textPri, letterSpacing: -0.6)),
            const SizedBox(height: 6),
            Text('Your hardware has 2 soil moisture sensors, so you can run\nup to 2 zones — assign a plant to each one.',
              style: TextStyle(color: textMut, fontSize: 14, height: 1.5)),
            const SizedBox(height: 28),

            // Zone count
            Text('Number of zones', style: TextStyle(color: textMut, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.5)),
            const SizedBox(height: 10),
            Row(
              children: List.generate(2, (i) {
                final n = i + 1;
                final selected = n == zoneCount;
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: i < 1 ? 8 : 0),
                    child: GestureDetector(
                      onTap: () => onZoneCountChanged(n),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        height: 48,
                        decoration: BoxDecoration(
                          color: selected ? hi.withValues(alpha: isDark ? 0.2 : 0.12) : surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: selected ? hi.withValues(alpha: 0.5) : border,
                            width: selected ? 1.5 : 1,
                          ),
                        ),
                        child: Center(
                          child: Text('$n', style: TextStyle(
                            color: selected ? hi : textMut,
                            fontWeight: FontWeight.w700, fontSize: 16,
                          )),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: 24),

            // Zone assignments
            Text('Assign plants to zones',
              style: TextStyle(color: textMut, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.5)),
            const SizedBox(height: 10),

            for (int z = 0; z < zoneCount; z++) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: elevated,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: border),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36, height: 36,
                      decoration: BoxDecoration(
                        color: hi.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Center(
                        child: Text('Z${z + 1}',
                          style: TextStyle(color: hi, fontWeight: FontWeight.w800, fontSize: 12)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: zoneAssignments[z] ?? allPlants.first.id,
                          dropdownColor: surface,
                          style: TextStyle(color: textPri, fontSize: 14, fontWeight: FontWeight.w600),
                          icon: Icon(Icons.expand_more_rounded, color: textMut, size: 20),
                          isExpanded: true,
                          items: allPlants.map((p) => DropdownMenuItem(
                            value: p.id,
                            child: Row(
                              children: [
                                Text(p.plantType.emoji, style: const TextStyle(fontSize: 16)),
                                const SizedBox(width: 8),
                                Text(p.name, style: TextStyle(color: textPri, fontSize: 14)),
                              ],
                            ),
                          )).toList(),
                          onChanged: (val) {
                            if (val != null) onAssignmentChanged(z, val);
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (z < zoneCount - 1) const SizedBox(height: 10),
            ],

            const SizedBox(height: 32),

            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 52,
                    child: OutlinedButton(
                      onPressed: onBack,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: const [
                          Icon(Icons.arrow_back_rounded, size: 18),
                          SizedBox(width: 6),
                          Text('Back'),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: SizedBox(
                    height: 52,
                    child: ElevatedButton(
                      onPressed: onNext,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: const [
                          Text('Next'),
                          SizedBox(width: 8),
                          Icon(Icons.arrow_forward_rounded, size: 18),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ── Page 3: Complete ──────────────────────────────────────────────────────────
class _CompletePage extends StatelessWidget {
  final bool isDark;
  final Color hi;
  final String deviceName;
  final int zoneCount;
  final Map<int, String> zoneAssignments;
  final bool saving;
  final String? error;
  final VoidCallback onBack, onComplete;

  const _CompletePage({
    required this.isDark, required this.hi,
    required this.deviceName, required this.zoneCount,
    required this.zoneAssignments,
    required this.saving, required this.error,
    required this.onBack, required this.onComplete,
  });

  @override
  Widget build(BuildContext context) {
    final surface  = isDark ? DarkColors.surface         : LightColors.surface;
    final border   = isDark ? DarkColors.border          : LightColors.border;
    final elevated = isDark ? DarkColors.surfaceElevated : LightColors.surfaceElevated;
    final textPri  = isDark ? DarkColors.textPrimary     : LightColors.textPrimary;
    final textMut  = isDark ? DarkColors.textMuted       : LightColors.textMuted;

    final allPlants = PlantDefaults.presets;

    PlantProfile? plantById(String id) {
      try { return allPlants.firstWhere((p) => p.id == id); } catch (_) { return null; }
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 40),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Success icon
            Container(
              width: 56, height: 56,
              decoration: BoxDecoration(
                color: AppColors.emerald.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.emerald.withValues(alpha: 0.3)),
              ),
              child: const Icon(Icons.check_circle_rounded, color: AppColors.emerald, size: 28),
            ),
            const SizedBox(height: 16),
            Text("You're all set!",
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: textPri, letterSpacing: -0.6)),
            const SizedBox(height: 6),
            Text("Your greenhouse is configured and ready to go.\nConnect your ESP32 whenever you're ready.",
              style: TextStyle(color: textMut, fontSize: 14, height: 1.5)),
            const SizedBox(height: 28),

            // Summary card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(20),
                border: isDark ? Border.all(color: border) : null,
                boxShadow: isDark ? [] : [
                  BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 20, offset: const Offset(0, 6)),
                ],
              ),
              child: Column(
                children: [
                  _SummaryRow(icon: Icons.developer_board_rounded, iconColor: hi,
                    label: 'Device', value: deviceName,
                    textPri: textPri, textMut: textMut, elevated: elevated),
                  const SizedBox(height: 12),
                  _SummaryRow(icon: Icons.grid_view_rounded, iconColor: AppColors.water,
                    label: 'Zones', value: '$zoneCount zone${zoneCount > 1 ? 's' : ''}',
                    textPri: textPri, textMut: textMut, elevated: elevated),
                  const SizedBox(height: 16),
                  // Zone list
                  for (int z = 0; z < zoneCount; z++) ...[
                    Builder(builder: (_) {
                      final plant = plantById(zoneAssignments[z] ?? '');
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            Container(
                              width: 28, height: 28,
                              decoration: BoxDecoration(
                                color: hi.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Center(
                                child: Text('Z${z + 1}',
                                  style: TextStyle(color: hi, fontWeight: FontWeight.w800, fontSize: 10)),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(plant?.plantType.emoji ?? '🪴', style: const TextStyle(fontSize: 16)),
                            const SizedBox(width: 8),
                            Text(plant?.name ?? 'Unknown',
                              style: TextStyle(color: textPri, fontSize: 13, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      );
                    }),
                  ],
                ],
              ),
            ),

            if (error != null) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                decoration: BoxDecoration(
                  color: AppColors.critical.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.critical.withValues(alpha: 0.3)),
                ),
                child: Text(error!, style: const TextStyle(color: AppColors.critical, fontSize: 13)),
              ),
            ],

            const SizedBox(height: 32),

            Row(
              children: [
                SizedBox(
                  height: 52,
                  child: OutlinedButton(
                    onPressed: saving ? null : onBack,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 4),
                      child: Icon(Icons.arrow_back_rounded, size: 20),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 52,
                    child: ElevatedButton(
                      onPressed: saving ? null : onComplete,
                      child: saving
                        ? const SizedBox(width: 20, height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: const [
                              Text('Go to Dashboard'),
                              SizedBox(width: 8),
                              Icon(Icons.arrow_forward_rounded, size: 18),
                            ],
                          ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final IconData icon;
  final Color iconColor, textPri, textMut, elevated;
  final String label, value;
  const _SummaryRow({required this.icon, required this.iconColor, required this.label,
    required this.value, required this.textPri, required this.textMut, required this.elevated});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 36, height: 36,
        decoration: BoxDecoration(color: elevated, borderRadius: BorderRadius.circular(10)),
        child: Icon(icon, color: iconColor, size: 18),
      ),
      const SizedBox(width: 12),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: textMut, fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 0.5)),
          Text(value, style: TextStyle(color: textPri, fontWeight: FontWeight.w600, fontSize: 14)),
        ],
      ),
    ],
  );
}
