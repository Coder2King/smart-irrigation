import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/push_notification_provider.dart';
import '../providers/theme_provider.dart';
import '../theme/app_theme.dart';

class MainScaffold extends ConsumerWidget {
  final Widget child;
  const MainScaffold({super.key, required this.child});

  static const _routes = ['/dashboard', '/plants', '/schedule', '/analytics', '/billing', '/settings'];

  int _selectedIndex(BuildContext context) {
    final path = GoRouterState.of(context).uri.path;
    for (int i = 0; i < _routes.length; i++) {
      if (path.startsWith(_routes[i])) return i;
    }
    return 0;
  }

  void _go(int index, BuildContext context) => context.go(_routes[index]);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark    = ref.watch(isDarkModeProvider);
    final idx       = _selectedIndex(context);
    final isDesktop = MediaQuery.of(context).size.width >= 800;

    // Registers the FCM token and wires up alert handling once per session.
    ref.watch(pushNotificationInitProvider);

    if (isDesktop) return _DesktopLayout(idx: idx, isDark: isDark, onNav: _go, child: child);
    return _MobileLayout(idx: idx, isDark: isDark, onNav: _go, child: child);
  }
}

// ── Desktop: NavigationRail sidebar ──────────────────────────────────────────
class _DesktopLayout extends ConsumerWidget {
  final Widget child;
  final int idx;
  final bool isDark;
  final void Function(int, BuildContext) onNav;
  const _DesktopLayout({required this.child, required this.idx, required this.isDark, required this.onNav});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hi      = isDark ? DarkColors.highlight     : LightColors.highlight;
    final surface = isDark ? DarkColors.surface        : LightColors.surface;
    final mut     = isDark ? DarkColors.textMuted      : LightColors.textMuted;
    final border  = isDark ? DarkColors.border         : LightColors.border;

    return Scaffold(
      body: Row(
        children: [
          Container(
            decoration: BoxDecoration(
              color: surface,
              border: Border(right: BorderSide(color: border, width: 1)),
            ),
            child: NavigationRail(
              backgroundColor: Colors.transparent,
              selectedIndex: idx,
              onDestinationSelected: (i) => onNav(i, context),
              indicatorColor: hi.withValues(alpha: 0.15),
              selectedIconTheme: IconThemeData(color: hi),
              unselectedIconTheme: IconThemeData(color: mut),
              labelType: NavigationRailLabelType.all,
              leading: Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: _LeafLogo(hi: hi),
              ),
              trailing: Padding(
                padding: const EdgeInsets.only(bottom: 24),
                child: _ThemeToggleButton(isDark: isDark),
              ),
              destinations: [
                _railDest(Icons.grid_view_rounded,       'Control',  mut, hi),
                _railDest(Icons.eco_rounded,             'Plants',   mut, hi),
                _railDest(Icons.schedule_rounded,        'Schedule', mut, hi),
                _railDest(Icons.insights_rounded,        'Insights', mut, hi),
                _railDest(Icons.water_drop_rounded,      'Utility',  mut, hi),
                _railDest(Icons.tune_rounded,            'Config',   mut, hi),
              ],
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }

  NavigationRailDestination _railDest(IconData icon, String label, Color mut, Color hi) {
    return NavigationRailDestination(
      icon:         Icon(icon, color: mut),
      selectedIcon: Icon(icon, color: hi),
      label:        Text(label),
    );
  }
}

// ── Mobile: floating glass pill bottom nav ────────────────────────────────────
class _MobileLayout extends ConsumerStatefulWidget {
  final Widget child;
  final int idx;
  final bool isDark;
  final void Function(int, BuildContext) onNav;
  const _MobileLayout({required this.child, required this.idx, required this.isDark, required this.onNav});

  @override
  ConsumerState<_MobileLayout> createState() => _MobileLayoutState();
}

class _MobileLayoutState extends ConsumerState<_MobileLayout> {
  bool _navVisible = true;

  @override
  void didUpdateWidget(covariant _MobileLayout oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Bring the bar back on tab changes so the new page starts unobscured.
    if (oldWidget.idx != widget.idx && !_navVisible) {
      setState(() => _navVisible = true);
    }
  }

  bool _onScrollNotification(UserScrollNotification notification) {
    switch (notification.direction) {
      case ScrollDirection.reverse:
      case ScrollDirection.forward:
        if (_navVisible) setState(() => _navVisible = false);
        break;
      case ScrollDirection.idle:
        if (!_navVisible) setState(() => _navVisible = true);
        break;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final hi      = widget.isDark ? DarkColors.highlight : LightColors.highlight;
    final surface = widget.isDark ? DarkColors.surface   : LightColors.surface;
    final mut     = widget.isDark ? DarkColors.textMuted  : LightColors.textMuted;

    return Scaffold(
      extendBody: true,
      // Minimal persistent top bar — logo left, theme toggle right
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(56),
        child: _TopBar(isDark: widget.isDark, hi: hi),
      ),
      body: NotificationListener<UserScrollNotification>(
        onNotification: _onScrollNotification,
        child: widget.child,
      ),
      bottomNavigationBar: SafeArea(
        child: AnimatedSlide(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeInOut,
          offset: _navVisible ? Offset.zero : const Offset(0, 2),
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 180),
            opacity: _navVisible ? 1 : 0,
            child: IgnorePointer(
              ignoring: !_navVisible,
              child: Container(
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(100),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: widget.isDark ? 0.3 : 0.08),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(100),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                    child: Container(
                      color: surface.withValues(alpha: 0.88),
                      child: NavigationBar(
                        backgroundColor: Colors.transparent,
                        elevation: 0,
                        height: 68,
                        selectedIndex: widget.idx,
                        onDestinationSelected: (i) => widget.onNav(i, context),
                        indicatorColor: hi.withValues(alpha: 0.18),
                        destinations: [
                          _dest(Icons.grid_view_rounded,  'Control',  mut, hi),
                          _dest(Icons.eco_rounded,        'Plants',   mut, hi),
                          _dest(Icons.schedule_rounded,   'Schedule', mut, hi),
                          _dest(Icons.insights_rounded,   'Insights', mut, hi),
                          _dest(Icons.water_drop_rounded, 'Utility',  mut, hi),
                          _dest(Icons.tune_rounded,       'Config',   mut, hi),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  NavigationDestination _dest(IconData icon, String label, Color mut, Color hi) {
    return NavigationDestination(
      icon:         Icon(icon, color: mut, size: 22),
      selectedIcon: Icon(icon, color: hi,  size: 22),
      label:        label,
    );
  }
}

// ── Persistent top app bar (mobile only) ─────────────────────────────────────
class _TopBar extends ConsumerWidget {
  final bool isDark;
  final Color hi;
  const _TopBar({required this.isDark, required this.hi});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bg      = isDark ? DarkColors.background : LightColors.background;
    final border  = isDark ? DarkColors.border      : LightColors.border;
    final textPri = isDark ? DarkColors.textPrimary : LightColors.textPrimary;

    return Container(
      decoration: BoxDecoration(
        color: bg,
        border: Border(bottom: BorderSide(color: border.withValues(alpha: 0.5))),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              _LeafLogo(hi: hi),
              const SizedBox(width: 10),
              Text(
                'Aquora',
                style: TextStyle(
                  color: textPri,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                ),
              ),
              const Spacer(),
              _ThemeToggleButton(isDark: isDark),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Aquora water-drop logo ────────────────────────────────────────────────────
class _LeafLogo extends StatelessWidget {
  final Color hi;
  const _LeafLogo({required this.hi});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 32, height: 32,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [hi, hi.withValues(alpha: 0.7)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(color: hi.withValues(alpha: 0.3), blurRadius: 8, offset: const Offset(0, 3)),
        ],
      ),
      child: const Icon(Icons.water_drop_rounded, color: Colors.white, size: 18),
    );
  }
}

// ── Theme toggle icon button ──────────────────────────────────────────────────
class _ThemeToggleButton extends ConsumerWidget {
  final bool isDark;
  const _ThemeToggleButton({required this.isDark});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mut = isDark ? DarkColors.textMuted : LightColors.textMuted;
    return IconButton(
      icon: Icon(
        isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
        color: mut,
        size: 22,
      ),
      tooltip: isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode',
      onPressed: () =>
          ref.read(isDarkModeProvider.notifier).state = !isDark,
    );
  }
}
