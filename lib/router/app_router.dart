import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/auth_provider.dart';
import '../providers/onboarding_provider.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/signup_screen.dart';
import '../screens/auth/verify_email_screen.dart';
import '../screens/onboarding/onboarding_screen.dart';
import '../screens/main_scaffold.dart';
import '../screens/dashboard/dashboard_screen.dart';
import '../screens/analytics/analytics_screen.dart';
import '../screens/billing/billing_screen.dart';
import '../screens/settings/settings_screen.dart';
import '../screens/plants/plant_profiles_screen.dart';
import '../screens/schedule/schedule_screen.dart';

final rootNavigatorKey  = GlobalKey<NavigatorState>();
final _shellNavigatorKey = GlobalKey<NavigatorState>();

// ChangeNotifier that fires whenever auth or onboarding state changes.
// Used as GoRouter.refreshListenable so the router re-evaluates redirects
// without recreating itself (recreating GoRouter during layout causes
// _RenderLayoutBuilder mutation errors).
class _RouterRefreshNotifier extends ChangeNotifier {
  _RouterRefreshNotifier(Ref ref) {
    ref.listen(authStateProvider,          (_, _) => notifyListeners());
    ref.listen(onboardingCompleteProvider, (_, _) => notifyListeners());
  }
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final notifier = _RouterRefreshNotifier(ref);

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/dashboard',
    refreshListenable: notifier,
    routes: [
      GoRoute(path: '/login',        builder: (context, state) => const LoginScreen()),
      GoRoute(path: '/signup',       builder: (context, state) => const SignupScreen()),
      GoRoute(path: '/verify-email', builder: (context, state) => const VerifyEmailScreen()),
      GoRoute(path: '/onboarding',   builder: (context, state) => const OnboardingScreen()),

      // ── Shell route (persistent bottom nav) ─────────────────────────────
      ShellRoute(
        navigatorKey: _shellNavigatorKey,
        builder: (context, state, child) => MainScaffold(child: child),
        routes: [
          GoRoute(path: '/dashboard', builder: (context, state) => const DashboardScreen()),
          GoRoute(path: '/plants',    builder: (context, state) => const PlantProfilesScreen()),
          GoRoute(path: '/schedule',  builder: (context, state) => const ScheduleScreen()),
          GoRoute(path: '/analytics', builder: (context, state) => const AnalyticsScreen()),
          GoRoute(path: '/billing',   builder: (context, state) => const BillingScreen()),
          GoRoute(path: '/settings',  builder: (context, state) => const SettingsScreen()),
        ],
      ),
    ],
    redirect: (context, state) {
      // Read fresh state each time the redirect is evaluated.
      final authAsync      = ref.read(authStateProvider);
      final onboardingAsync = ref.read(onboardingCompleteProvider);

      final user = authAsync.value;
      final path = state.uri.path;

      final isAuthRoute    = path == '/login' || path == '/signup';
      final isVerifyRoute  = path == '/verify-email';
      final isOnboardRoute = path == '/onboarding';

      // 1. Auth still loading — stay put
      if (authAsync.isLoading) return null;

      // 2. Not logged in
      if (user == null) {
        return isAuthRoute ? null : '/login';
      }

      // 3. Logged in but email not verified
      if (!user.emailVerified) {
        return isVerifyRoute ? null : '/verify-email';
      }

      // 4. Verified — check onboarding (still loading → stay put)
      if (!onboardingAsync.hasValue) return null;

      final onboarded = onboardingAsync.value!;
      if (!onboarded) {
        return isOnboardRoute ? null : '/onboarding';
      }

      // 5. Fully set up — redirect away from auth/verify/onboarding pages
      if (isAuthRoute || isVerifyRoute || isOnboardRoute) return '/dashboard';
      return null;
    },
  );
});