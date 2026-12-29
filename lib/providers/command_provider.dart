import 'package:firebase_database/firebase_database.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../constants/app_constants.dart';
import 'auth_provider.dart';

// ── Stream: reads auto_mode flag from Firebase (default true = autonomous) ────
final autoModeProvider = StreamProvider<bool>((ref) {
  final user = ref.watch(currentUserProvider);
  final path = '${AppConstants.commands(user.uid)}/auto_mode';

  return FirebaseDatabase.instance.ref(path).onValue.map((event) {
    final val = event.snapshot.value;
    if (val == null) return true;
    if (val is bool) return val;
    if (val is int) return val == 1;
    return true;
  });
});

// ── Rain-skip decision state ─────────────────────────────────────────────────
// `date`/`promptedDate` are YYYY-MM-DD strings (or null if never set).
typedef WeatherSkipState = ({bool skip, String? date, String? promptedDate});

// ── Stream: reads the user's rain-skip decision (and whether they've already
// been asked today) from Firebase ────────────────────────────────────────────
final weatherSkipStateProvider = StreamProvider<WeatherSkipState>((ref) {
  final uid = ref.watch(currentUserProvider).uid;

  return FirebaseDatabase.instance.ref(AppConstants.commands(uid)).onValue.map((event) {
    final raw = event.snapshot.value;
    final map = raw is Map ? raw : const {};
    return (
      skip: map['weather_skip'] == true,
      date: map['weather_skip_date'] as String?,
      promptedDate: map['weather_skip_prompted_date'] as String?,
    );
  });
});

// ── Write: pump toggles + auto mode ──────────────────────────────────────────
class CommandNotifier extends Notifier<void> {
  @override
  void build() {}

  Future<void> setPump(int pumpNumber, bool state) async {
    final uid = ref.read(currentUserProvider).uid;
    await FirebaseDatabase.instance
        .ref('${AppConstants.commands(uid)}/pump$pumpNumber')
        .set(state);
  }

  Future<void> setAutoMode(bool auto) async {
    final uid = ref.read(currentUserProvider).uid;
    await FirebaseDatabase.instance
        .ref('${AppConstants.commands(uid)}/auto_mode')
        .set(auto);
  }

  /// Records the user's response to a rain-expected prompt for [dateYmd]
  /// (YYYY-MM-DD). [skip] tells the gateway firmware whether to skip today's
  /// scheduled irrigation; `weather_skip_prompted_date` is also stamped so the
  /// app doesn't ask again for the same day. The firmware ignores a stale
  /// `weather_skip` flag once `weather_skip_date` no longer matches today.
  Future<void> respondToWeatherSkip(bool skip, String dateYmd) async {
    final uid = ref.read(currentUserProvider).uid;
    await FirebaseDatabase.instance.ref(AppConstants.commands(uid)).update({
      'weather_skip': skip,
      'weather_skip_date': dateYmd,
      'weather_skip_prompted_date': dateYmd,
    });
  }
}

final commandProvider =
    NotifierProvider<CommandNotifier, void>(CommandNotifier.new);
