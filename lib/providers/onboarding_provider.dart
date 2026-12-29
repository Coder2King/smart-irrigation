import 'package:firebase_database/firebase_database.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'auth_provider.dart';

// Returns true if the user has completed onboarding OR already has zone_count set (existing users).
// Returns false if the config node is empty — triggers the onboarding wizard.
// Returns true for unauthenticated / unverified states so the router handles those separately.
final onboardingCompleteProvider = StreamProvider<bool>((ref) {
  final authAsync = ref.watch(authStateProvider);
  final user = authAsync.value;

  if (user == null || !user.emailVerified) return Stream.value(true);

  return FirebaseDatabase.instance
      .ref('users/${user.uid}/config')
      .onValue
      .map((event) {
        final data = event.snapshot.value;
        if (data == null) return false;
        final map = data as Map<dynamic, dynamic>;
        return map['onboarding_complete'] == true || map['zone_count'] != null;
      });
});

class OnboardingNotifier extends Notifier<void> {
  @override
  void build() {}

  Future<void> completeOnboarding({
    required String deviceName,
    required int zoneCount,
    required Map<int, String> zoneAssignments,
  }) async {
    final uid = ref.read(currentUserProvider).uid;
    final db = FirebaseDatabase.instance.ref();

    await db.child('users/$uid/config').update({
      'device_name': deviceName.trim(),
      'zone_count': zoneCount,
      'onboarding_complete': true,
    });

    final assignMap = <String, dynamic>{};
    for (final entry in zoneAssignments.entries) {
      assignMap['z${entry.key}'] = entry.value;
    }
    await db.child('users/$uid/zone_assignments').set(assignMap);
  }
}

final onboardingNotifierProvider =
    NotifierProvider<OnboardingNotifier, void>(OnboardingNotifier.new);
