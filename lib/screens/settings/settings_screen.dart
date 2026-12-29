import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../constants/app_constants.dart';
import '../../models/calibration_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/calibration_provider.dart';
import '../../providers/device_provider.dart';
import '../../providers/push_notification_provider.dart';
import '../../providers/telemetry_provider.dart';
import '../../providers/theme_provider.dart';
import '../../providers/weather_provider.dart';
import '../../screens/calibration/flow_calibration_screen.dart';
import '../../screens/calibration/soil_calibration_screen.dart';
import '../../screens/calibration/tank_calibration_screen.dart';
import '../../screens/device/device_pairing_screen.dart';
import '../../theme/app_theme.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark  = ref.watch(isDarkModeProvider);
    final user    = FirebaseAuth.instance.currentUser;
    final textPri = isDark ? DarkColors.textPrimary : LightColors.textPrimary;
    final textMut = isDark ? DarkColors.textMuted   : LightColors.textMuted;
    final hi      = isDark ? DarkColors.highlight   : LightColors.highlight;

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
                    Text('System Config',
                        style: TextStyle(
                            fontSize: 26, fontWeight: FontWeight.w800,
                            color: textPri, letterSpacing: -0.8)),
                    const SizedBox(height: 4),
                    Text('Manage preferences, account, and device settings.',
                        style: TextStyle(color: textMut, fontSize: 13)),
                  ],
                ),
              ),
            ),

            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 120),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [

                    // ── User profile card ──────────────────────────────────
                    if (user != null) _ProfileCard(user: user, isDark: isDark, hi: hi),
                    if (user != null) const SizedBox(height: 32),

                    // ── Device ───────────────────────────────────────────
                    _SectionLabel(label: 'DEVICE', textMut: textMut),
                    const SizedBox(height: 12),
                    _DeviceCard(isDark: isDark, hi: hi),
                    const SizedBox(height: 32),

                    // ── Sensor Calibration ─────────────────────────────
                    _SectionLabel(label: 'SENSOR CALIBRATION', textMut: textMut),
                    const SizedBox(height: 12),
                    _SettingsCard(
                      isDark: isDark,
                      children: [
                        _SettingsTile(
                          icon: Icons.water_drop_outlined,
                          iconColor: AppColors.water,
                          title: 'Water Tank Level',
                          subtitle: 'Calibrate raw sensor readings to litres using a measuring container',
                          trailing: Icon(Icons.chevron_right_rounded, color: textMut),
                          isDark: isDark,
                          onTap: () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => const TankCalibrationScreen(),
                          )),
                        ),
                        _Divider(isDark: isDark),
                        _SettingsTile(
                          icon: Icons.speed_rounded,
                          iconColor: AppColors.emerald,
                          title: 'Flow Sensor',
                          subtitle: 'Run a measured test to correct the flow rate reading',
                          trailing: Icon(Icons.chevron_right_rounded, color: textMut),
                          isDark: isDark,
                          onTap: () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => const FlowCalibrationScreen(),
                          )),
                        ),
                        _Divider(isDark: isDark),
                        _SettingsTile(
                          icon: Icons.eco_outlined,
                          iconColor: AppColors.emerald,
                          title: 'Soil Moisture Sensor',
                          subtitle: 'Record dry/wet reference points for an accurate moisture %',
                          trailing: Icon(Icons.chevron_right_rounded, color: textMut),
                          isDark: isDark,
                          onTap: () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => const SoilCalibrationScreen(),
                          )),
                        ),
                      ],
                    ),
                    const SizedBox(height: 32),

                    // ── Farm Location ───────────────────────────────────
                    _SectionLabel(label: 'FARM LOCATION', textMut: textMut),
                    const SizedBox(height: 12),
                    _FarmLocationCard(isDark: isDark, hi: hi),
                    const SizedBox(height: 32),

                    // ── Appearance ────────────────────────────────────────
                    _SectionLabel(label: 'APPEARANCE', textMut: textMut),
                    const SizedBox(height: 12),
                    _SettingsCard(
                      isDark: isDark,
                      children: [
                        _SettingsTile(
                          icon: isDark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
                          iconColor: isDark ? DarkColors.highlight : LightColors.highlight,
                          title: 'Dark Mode',
                          subtitle: isDark ? 'Greenhouse at Night theme' : 'Botanical Ecosystem theme',
                          trailing: Switch.adaptive(
                            value: isDark,
                            activeTrackColor: hi.withValues(alpha: 0.4),
                            activeThumbColor: hi,
                            onChanged: (v) =>
                                ref.read(isDarkModeProvider.notifier).state = v,
                          ),
                          isDark: isDark,
                        ),
                      ],
                    ),
                    const SizedBox(height: 32),

                    // ── Notifications ───────────────────────────────────────
                    _SectionLabel(label: 'NOTIFICATIONS', textMut: textMut),
                    const SizedBox(height: 12),
                    _NotificationsCard(isDark: isDark, hi: hi),
                    const SizedBox(height: 32),

                    // ── Account & Security ────────────────────────────────
                    _SectionLabel(label: 'ACCOUNT & SECURITY', textMut: textMut),
                    const SizedBox(height: 12),
                    _SettingsCard(
                      isDark: isDark,
                      children: [
                        _SettingsTile(
                          icon: Icons.lock_reset_rounded,
                          iconColor: AppColors.water,
                          title: 'Reset Password',
                          subtitle: 'Send reset link to ${user?.email ?? 'your email'}',
                          trailing: Icon(Icons.chevron_right_rounded,
                              color: isDark ? DarkColors.textMuted : LightColors.textMuted),
                          isDark: isDark,
                          onTap: () => _sendPasswordReset(context, user),
                        ),
                        _Divider(isDark: isDark),
                        _SettingsTile(
                          icon: Icons.logout_rounded,
                          iconColor: AppColors.critical,
                          title: 'Sign Out',
                          subtitle: 'End your current session',
                          trailing: const SizedBox.shrink(),
                          isDark: isDark,
                          titleColor: AppColors.critical,
                          onTap: () => _confirmSignOut(context, ref),
                        ),
                      ],
                    ),
                    const SizedBox(height: 32),

                    // ── System ────────────────────────────────────────────
                    _SectionLabel(label: 'SYSTEM', textMut: textMut),
                    const SizedBox(height: 12),
                    _SettingsCard(
                      isDark: isDark,
                      children: [
                        _InfoTile(
                          icon: Icons.router_rounded,
                          iconColor: AppColors.emerald,
                          label: 'Gateway Node',
                          value: AppConstants.kDeviceId,
                          isDark: isDark,
                        ),
                        _Divider(isDark: isDark),
                        _InfoTile(
                          icon: Icons.water_drop_outlined,
                          iconColor: AppColors.water,
                          label: 'Water Tariff',
                          value: 'RM ${AppConstants.kWaterTariff.toStringAsFixed(2)} / m³',
                          isDark: isDark,
                        ),
                        _Divider(isDark: isDark),
                        _InfoTile(
                          icon: Icons.sensors_rounded,
                          iconColor: AppColors.sun,
                          label: 'Protocol',
                          value: 'XBee 802.15.4 Mesh',
                          isDark: isDark,
                        ),
                        _Divider(isDark: isDark),
                        _InfoTile(
                          icon: Icons.cloud_done_rounded,
                          iconColor: hi,
                          label: 'Cloud Backend',
                          value: 'Firebase Realtime Database',
                          isDark: isDark,
                        ),
                      ],
                    ),
                    const SizedBox(height: 32),

                    // ── About ─────────────────────────────────────────────
                    _SectionLabel(label: 'ABOUT', textMut: textMut),
                    const SizedBox(height: 12),
                    _SettingsCard(
                      isDark: isDark,
                      children: [
                        _InfoTile(
                          icon: Icons.water_drop_rounded,
                          iconColor: hi,
                          label: 'Application',
                          value: 'Aquora',
                          isDark: isDark,
                        ),
                        _Divider(isDark: isDark),
                        _InfoTile(
                          icon: Icons.school_rounded,
                          iconColor: AppColors.water,
                          label: 'Institution',
                          value: 'Universiti Teknologi Malaysia',
                          isDark: isDark,
                        ),
                        _Divider(isDark: isDark),
                        _InfoTile(
                          icon: Icons.person_rounded,
                          iconColor: AppColors.emerald,
                          label: 'Developer',
                          value: 'Omar Mohamed Ahmed Soultan',
                          isDark: isDark,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _sendPasswordReset(BuildContext context, User? user) {
    final email = user?.email;
    if (email == null) return;
    FirebaseAuth.instance.sendPasswordResetEmail(email: email);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Password reset link sent!'),
        backgroundColor: AppColors.emerald,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  void _confirmSignOut(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Sign Out?'),
        content: const Text('You will be returned to the login screen.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              await ref.read(authNotifierProvider.notifier).signOut();
              if (context.mounted) context.go('/login');
            },
            child: const Text('Sign Out',
                style: TextStyle(color: AppColors.critical)),
          ),
        ],
      ),
    );
  }
}

// ── Profile card ──────────────────────────────────────────────────────────────
class _ProfileCard extends StatelessWidget {
  final User user;
  final bool isDark;
  final Color hi;
  const _ProfileCard({required this.user, required this.isDark, required this.hi});

  @override
  Widget build(BuildContext context) {
    final surface  = isDark ? DarkColors.surface     : LightColors.surface;
    final textPri  = isDark ? DarkColors.textPrimary : LightColors.textPrimary;
    final textMut  = isDark ? DarkColors.textMuted   : LightColors.textMuted;
    final initials = (user.displayName?.isNotEmpty == true)
        ? user.displayName![0].toUpperCase()
        : (user.email?[0].toUpperCase() ?? '?');

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: hi.withValues(alpha: 0.25)),
        boxShadow: isDark
            ? []
            : [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: Row(
        children: [
          // Avatar
          Container(
            width: 56, height: 56,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [hi, hi.withValues(alpha: 0.6)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(initials,
                  style: const TextStyle(
                      color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.displayName?.isNotEmpty == true
                      ? user.displayName!
                      : 'Greenhouse User',
                  style: TextStyle(
                      color: textPri, fontSize: 17,
                      fontWeight: FontWeight.w700, letterSpacing: -0.3),
                ),
                const SizedBox(height: 3),
                Text(user.email ?? '',
                    style: TextStyle(color: textMut, fontSize: 13)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: hi.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(100),
              border: Border.all(color: hi.withValues(alpha: 0.3)),
            ),
            child: Text('ACTIVE',
                style: TextStyle(
                    color: hi, fontSize: 9,
                    fontWeight: FontWeight.w800, letterSpacing: 0.8)),
          ),
        ],
      ),
    );
  }
}

// ── Reusable settings components ──────────────────────────────────────────────
class _SectionLabel extends StatelessWidget {
  final String label;
  final Color textMut;
  const _SectionLabel({required this.label, required this.textMut});

  @override
  Widget build(BuildContext context) => Text(label,
      style: TextStyle(
          color: textMut, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.2));
}

class _SettingsCard extends StatelessWidget {
  final List<Widget> children;
  final bool isDark;
  const _SettingsCard({required this.children, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final surface = isDark ? DarkColors.surface : LightColors.surface;
    final border  = isDark ? DarkColors.border  : LightColors.border;
    return Container(
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: border),
        boxShadow: isDark
            ? []
            : [BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(children: children),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title, subtitle;
  final Widget trailing;
  final bool isDark;
  final Color? titleColor;
  final VoidCallback? onTap;
  const _SettingsTile({
    required this.icon, required this.iconColor,
    required this.title, required this.subtitle,
    required this.trailing, required this.isDark,
    this.titleColor, this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final textPri = isDark ? DarkColors.textPrimary : LightColors.textPrimary;
    final textMut = isDark ? DarkColors.textMuted   : LightColors.textMuted;

    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      leading: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.1), shape: BoxShape.circle),
        child: Icon(icon, color: iconColor, size: 20),
      ),
      title: Text(title,
          style: TextStyle(
              color: titleColor ?? textPri, fontWeight: FontWeight.w700, fontSize: 15)),
      subtitle: Text(subtitle, style: TextStyle(color: textMut, fontSize: 12)),
      trailing: trailing,
    );
  }
}

class _InfoTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label, value;
  final bool isDark;
  const _InfoTile({
    required this.icon, required this.iconColor,
    required this.label, required this.value, required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final textPri = isDark ? DarkColors.textPrimary : LightColors.textPrimary;
    final textMut = isDark ? DarkColors.textMuted   : LightColors.textMuted;

    return ListTile(
      contentPadding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      leading: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.1), shape: BoxShape.circle),
        child: Icon(icon, color: iconColor, size: 20),
      ),
      title: Text(label, style: TextStyle(color: textMut, fontSize: 12)),
      subtitle: Text(value,
          style: TextStyle(color: textPri, fontWeight: FontWeight.w600, fontSize: 14)),
    );
  }
}

class _Divider extends StatelessWidget {
  final bool isDark;
  const _Divider({required this.isDark});

  @override
  Widget build(BuildContext context) => Divider(
      color: isDark ? DarkColors.border : LightColors.border,
      height: 1, indent: 64, endIndent: 16);
}

// ── Notifications card ───────────────────────────────────────────────────────
class _NotificationsCard extends ConsumerWidget {
  final bool isDark;
  final Color hi;
  const _NotificationsCard({required this.isDark, required this.hi});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(pushNotificationsEnabledProvider).value ?? true;

    return _SettingsCard(
      isDark: isDark,
      children: [
        _SettingsTile(
          icon: Icons.notifications_active_rounded,
          iconColor: hi,
          title: 'Critical Alert Push Notifications',
          subtitle: 'Get notified on this device for dry-well, leak, and tank alerts',
          trailing: Switch.adaptive(
            value: enabled,
            activeTrackColor: hi.withValues(alpha: 0.4),
            activeThumbColor: hi,
            onChanged: (v) =>
                ref.read(pushNotificationNotifierProvider.notifier).setEnabled(v),
          ),
          isDark: isDark,
        ),
      ],
    );
  }
}

// ── Farm location card ──────────────────────────────────────────────────────
class _FarmLocationCard extends ConsumerStatefulWidget {
  final bool isDark;
  final Color hi;
  const _FarmLocationCard({required this.isDark, required this.hi});

  @override
  ConsumerState<_FarmLocationCard> createState() => _FarmLocationCardState();
}

class _FarmLocationCardState extends ConsumerState<_FarmLocationCard> {
  final _latCtrl = TextEditingController();
  final _lonCtrl = TextEditingController();
  final _labelCtrl = TextEditingController();
  bool _saving = false;
  bool _loaded = false;

  @override
  void dispose() {
    _latCtrl.dispose();
    _lonCtrl.dispose();
    _labelCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final lat = double.tryParse(_latCtrl.text.trim());
    final lon = double.tryParse(_lonCtrl.text.trim());
    if (lat == null || lon == null ||
        lat < -90 || lat > 90 || lon < -180 || lon > 180) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter valid latitude/longitude values.')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      await ref.read(farmLocationNotifierProvider.notifier).setLocation(
            lat: lat,
            lon: lon,
            label: _labelCtrl.text,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Farm location saved!'),
            backgroundColor: AppColors.emerald,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final surface = widget.isDark ? DarkColors.surface : LightColors.surface;
    final border  = widget.isDark ? DarkColors.border  : LightColors.border;
    final textPri = widget.isDark ? DarkColors.textPrimary : LightColors.textPrimary;
    final textMut = widget.isDark ? DarkColors.textMuted   : LightColors.textMuted;

    // Pre-fill the fields once the saved location loads, without clobbering
    // text the user is currently typing.
    ref.listen(farmLocationProvider, (previous, next) {
      final loc = next.value;
      if (!_loaded && loc != null) {
        _latCtrl.text = loc.lat.toString();
        _lonCtrl.text = loc.lon.toString();
        _labelCtrl.text = loc.label;
        _loaded = true;
      }
    });

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border),
        boxShadow: widget.isDark
            ? []
            : [BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                    color: widget.hi.withValues(alpha: 0.1), shape: BoxShape.circle),
                child: Icon(Icons.location_on_rounded, color: widget.hi, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Farm Coordinates',
                        style: TextStyle(color: textPri, fontWeight: FontWeight.w700, fontSize: 15)),
                    const SizedBox(height: 2),
                    Text('Used to fetch weather forecasts for rain-skip irrigation',
                        style: TextStyle(color: textMut, fontSize: 12)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _LocationField(
                  controller: _latCtrl, label: 'Latitude', hint: 'e.g. 3.1390',
                  isDark: widget.isDark, numeric: true,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _LocationField(
                  controller: _lonCtrl, label: 'Longitude', hint: 'e.g. 101.6869',
                  isDark: widget.isDark, numeric: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _LocationField(
            controller: _labelCtrl, label: 'Label (optional)', hint: 'e.g. Main Greenhouse',
            isDark: widget.isDark, numeric: false,
          ),
          const SizedBox(height: 8),
          Text(
            'Tip: long-press a spot on Google Maps to copy its coordinates.',
            style: TextStyle(color: textMut, fontSize: 11),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _saving ? null : _save,
              style: ElevatedButton.styleFrom(
                backgroundColor: widget.hi,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: _saving
                  ? const SizedBox(
                      width: 18, height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Save Location', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }
}

class _LocationField extends StatelessWidget {
  final TextEditingController controller;
  final String label, hint;
  final bool isDark;
  final bool numeric;
  const _LocationField({
    required this.controller, required this.label, required this.hint,
    required this.isDark, required this.numeric,
  });

  @override
  Widget build(BuildContext context) {
    final surface = isDark ? DarkColors.surfaceElevated : LightColors.surfaceElevated;
    final border  = isDark ? DarkColors.border  : LightColors.border;
    final textPri = isDark ? DarkColors.textPrimary : LightColors.textPrimary;
    final textMut = isDark ? DarkColors.textMuted   : LightColors.textMuted;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(color: textMut, fontSize: 11, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: border),
          ),
          child: TextField(
            controller: controller,
            keyboardType: numeric
                ? const TextInputType.numberWithOptions(decimal: true, signed: true)
                : TextInputType.text,
            style: TextStyle(color: textPri, fontSize: 14),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: TextStyle(color: textMut.withValues(alpha: 0.5)),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            ),
          ),
        ),
      ],
    );
  }
}

// ── Device card ───────────────────────────────────────────────────────────────
class _DeviceCard extends ConsumerWidget {
  final bool isDark;
  final Color hi;
  const _DeviceCard({required this.isDark, required this.hi});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surface  = isDark ? DarkColors.surface         : LightColors.surface;
    final border   = isDark ? DarkColors.border          : LightColors.border;
    final elevated = isDark ? DarkColors.surfaceElevated : LightColors.surfaceElevated;
    final textPri  = isDark ? DarkColors.textPrimary     : LightColors.textPrimary;
    final textMut  = isDark ? DarkColors.textMuted       : LightColors.textMuted;

    final pairing     = ref.watch(devicePairingProvider);
    final config      = ref.watch(deviceConfigProvider).value;
    final isPaired    = pairing.status == PairingStatus.paired ||
                        (config?['device_paired'] == true);
    final deviceName  = pairing.deviceName ??
                        (config?['device_name'] as String?) ?? 'My Device';

    return Container(
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(20),
        border: isDark ? Border.all(color: border) : null,
        boxShadow: isDark ? [] : [
          BoxShadow(color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 16, offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        children: [
          // Current device status
          ListTile(
            contentPadding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            leading: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: (isPaired ? AppColors.emerald : textMut)
                  .withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.developer_board_rounded,
                color: isPaired ? AppColors.emerald : textMut, size: 20),
            ),
            title: Text(
              isPaired ? deviceName : 'No device linked',
              style: TextStyle(color: textPri, fontWeight: FontWeight.w600, fontSize: 14)),
            subtitle: Text(
              isPaired ? 'Device is linked to your account' : 'Link a controller to start irrigating',
              style: TextStyle(color: textMut, fontSize: 12)),
            trailing: isPaired
              ? Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppColors.emerald.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.emerald.withValues(alpha: 0.3)),
                  ),
                  child: const Text('LINKED',
                    style: TextStyle(color: AppColors.emerald,
                      fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 0.8)),
                )
              : null,
          ),

          Divider(color: isDark ? DarkColors.border : LightColors.border,
            height: 1, indent: 16, endIndent: 16),

          // Link quality (XBee RSSI + estimated distance)
          _LinkQualityRow(textPri: textPri, textMut: textMut),

          Divider(color: isDark ? DarkColors.border : LightColors.border,
            height: 1, indent: 16, endIndent: 16),

          // Link / re-link button
          ListTile(
            contentPadding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            leading: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: hi.withValues(alpha: 0.1), shape: BoxShape.circle),
              child: Icon(Icons.add_link_rounded, color: hi, size: 20),
            ),
            title: Text(isPaired ? 'Link a different device' : 'Link new device',
              style: TextStyle(color: textPri, fontWeight: FontWeight.w600, fontSize: 14)),
            subtitle: Text('Use a pairing code to connect your ESP8266 gateway',
              style: TextStyle(color: textMut, fontSize: 12)),
            trailing: Icon(Icons.chevron_right_rounded, color: textMut),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => DevicePairingScreen(deviceName: deviceName),
            )),
          ),

          // Firmware paths button
          ListTile(
            contentPadding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            leading: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.water.withValues(alpha: 0.1), shape: BoxShape.circle),
              child: const Icon(Icons.code_rounded, color: AppColors.water, size: 20),
            ),
            title: Text('Firmware paths',
              style: TextStyle(color: textPri, fontWeight: FontWeight.w600, fontSize: 14)),
            subtitle: Text('View Firebase RTDB paths for ESP32 firmware',
              style: TextStyle(color: textMut, fontSize: 12)),
            trailing: Icon(Icons.chevron_right_rounded, color: textMut),
            onTap: () => _showFirmwarePaths(context, ref, elevated, textPri, textMut, hi, border),
          ),
        ],
      ),
    );
  }

  void _showFirmwarePaths(BuildContext context, WidgetRef ref,
    Color elevated, Color textPri, Color textMut, Color hi, Color border) {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? 'your-uid';
    showModalBottomSheet(
      context: context,
      backgroundColor: elevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(width: 40, height: 4,
                decoration: BoxDecoration(
                  color: textMut.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2))),
            ),
            const SizedBox(height: 20),
            Text('ESP32 Firmware Paths',
              style: TextStyle(color: textPri, fontWeight: FontWeight.w800, fontSize: 18)),
            const SizedBox(height: 4),
            Text('Configure your ESP32 firmware to use these Firebase RTDB paths.',
              style: TextStyle(color: textMut, fontSize: 13)),
            const SizedBox(height: 20),
            _PathRow(label: 'Telemetry (write)', value: 'users/$uid/telemetry/latest',
              textPri: textPri, textMut: textMut, hi: hi, border: border),
            const SizedBox(height: 10),
            _PathRow(label: 'Commands (read)', value: 'users/$uid/controls/thresholds',
              textPri: textPri, textMut: textMut, hi: hi, border: border),
            const SizedBox(height: 10),
            _PathRow(label: 'Your UID', value: uid,
              textPri: textPri, textMut: textMut, hi: hi, border: border),
          ],
        ),
      ),
    );
  }
}

// ── Link quality (XBee RSSI + estimated distance) ────────────────────────────
enum _SignalQuality {
  good, fair, weak;

  // Typical XBee 802.15.4 RSSI bands.
  static _SignalQuality fromRssi(double rssi) {
    if (rssi >= -50) return _SignalQuality.good;
    if (rssi >= -75) return _SignalQuality.fair;
    return _SignalQuality.weak;
  }

  Color get color => switch (this) {
        _SignalQuality.good => AppColors.emerald,
        _SignalQuality.fair => AppColors.warning,
        _SignalQuality.weak => AppColors.critical,
      };

  String get label => switch (this) {
        _SignalQuality.good => 'Good',
        _SignalQuality.fair => 'Fair',
        _SignalQuality.weak => 'Weak',
      };

  int get bars => switch (this) {
        _SignalQuality.good => 3,
        _SignalQuality.fair => 2,
        _SignalQuality.weak => 1,
      };
}

class _SignalBars extends StatelessWidget {
  final _SignalQuality quality;
  const _SignalBars({required this.quality});

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: List.generate(3, (i) {
          final filled = i < quality.bars;
          return Container(
            width: 4,
            height: 6.0 + i * 4,
            margin: const EdgeInsets.only(right: 2),
            decoration: BoxDecoration(
              color: filled ? quality.color : quality.color.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(2),
            ),
          );
        }),
      );
}

class _LinkQualityRow extends ConsumerWidget {
  final Color textPri, textMut;
  const _LinkQualityRow({required this.textPri, required this.textMut});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rssi = ref.watch(telemetryProvider).value?.xbeeRssiDbm;

    if (rssi == null) {
      return ListTile(
        contentPadding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
              color: textMut.withValues(alpha: 0.1), shape: BoxShape.circle),
          child: Icon(Icons.signal_cellular_nodata_rounded, color: textMut, size: 20),
        ),
        title: Text('Link Quality',
            style: TextStyle(color: textPri, fontWeight: FontWeight.w600, fontSize: 14)),
        subtitle: Text('Signal data unavailable — reflash gateway firmware to enable',
            style: TextStyle(color: textMut, fontSize: 12)),
      );
    }

    final rssiRef = ref.watch(calibrationProvider).value?.rssiRef ?? RssiReference.empty;
    final quality = _SignalQuality.fromRssi(rssi);
    final distance = rssiRef.estimateDistanceM(rssi);

    return ListTile(
      contentPadding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      leading: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
            color: quality.color.withValues(alpha: 0.1), shape: BoxShape.circle),
        child: Icon(Icons.sensors_rounded, color: quality.color, size: 20),
      ),
      title: Row(
        children: [
          Text('Link Quality',
              style: TextStyle(color: textPri, fontWeight: FontWeight.w600, fontSize: 14)),
          const SizedBox(width: 8),
          _SignalBars(quality: quality),
        ],
      ),
      subtitle: Text(
          '${rssi.toStringAsFixed(0)} dBm · ${quality.label} · ~${distance.toStringAsFixed(1)} m away',
          style: TextStyle(color: textMut, fontSize: 12)),
      trailing: TextButton(
        onPressed: () => _calibrateDistance(context, ref, rssi),
        child: const Text('Calibrate', style: TextStyle(fontSize: 12)),
      ),
    );
  }

  void _calibrateDistance(BuildContext context, WidgetRef ref, double currentRssi) {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Calibrate Distance'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Place the two devices at a known distance apart, then enter '
              'that distance below. The current signal strength is recorded '
              'as the reference point for future estimates.',
            ),
            const SizedBox(height: 16),
            TextField(
              controller: ctrl,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                  labelText: 'Distance (metres)', hintText: 'e.g. 5.0'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(
            onPressed: () async {
              final d = double.tryParse(ctrl.text.trim());
              if (d == null || d <= 0) return;
              await ref.read(calibrationNotifierProvider.notifier).saveRssiReference(
                    RssiReference(rssiDbm: currentRssi, distanceM: d),
                  );
              if (ctx.mounted) Navigator.pop(ctx);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: const Text('Distance reference saved!'),
                  backgroundColor: AppColors.emerald,
                  behavior: SnackBarBehavior.floating,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ));
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}

class _PathRow extends StatelessWidget {
  final String label, value;
  final Color textPri, textMut, hi, border;
  const _PathRow({required this.label, required this.value,
    required this.textPri, required this.textMut, required this.hi, required this.border});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: TextStyle(color: textMut,
        fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 0.4)),
      const SizedBox(height: 4),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: border)),
        child: Row(
          children: [
            Expanded(child: Text(value,
              style: TextStyle(color: textPri, fontSize: 12, fontFamily: 'monospace'),
              overflow: TextOverflow.ellipsis)),
            GestureDetector(
              onTap: () {
                Clipboard.setData(ClipboardData(text: value));
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: const Text('Copied to clipboard'),
                  duration: const Duration(seconds: 1),
                  behavior: SnackBarBehavior.floating,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ));
              },
              child: Icon(Icons.copy_rounded, size: 15, color: textMut),
            ),
          ],
        ),
      ),
    ],
  );
}
