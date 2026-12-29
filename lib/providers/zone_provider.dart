import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../constants/app_constants.dart';
import 'auth_provider.dart';

// Single-zone hardware — always 1
final zoneCountProvider = StreamProvider<int>((ref) => Stream.value(1));

// ── Zone assignments: zoneIndex → plant_id ────────────────────────────────────
//
// Keys are stored as "z0", "z1", "z2"… (non-numeric) to prevent Firebase RTDB
// from coercing the object into a JavaScript-style array when all keys are
// consecutive integers — which would break the Dart cast to Map<dynamic,dynamic>.
final zoneAssignmentsProvider = StreamProvider<Map<int, String>>((ref) {
  final uid = ref.watch(currentUserProvider).uid;

  return FirebaseDatabase.instance
      .ref(AppConstants.zoneAssignments(uid))
      .onValue
      .map((e) {
        final raw = e.snapshot.value;
        if (raw == null) return _defaults;

        final result = <int, String>{};

        if (raw is List) {
          // Legacy: Firebase coerced old integer-keyed data into a List.
          for (int i = 0; i < raw.length; i++) {
            if (raw[i] != null) result[i] = raw[i].toString();
          }
        } else if (raw is Map) {
          for (final entry in raw.entries) {
            final key = entry.key.toString();
            int? idx;
            if (key.startsWith('z')) {
              // New format: "z0", "z1", …
              idx = int.tryParse(key.substring(1));
            } else {
              // Old format: "0", "1", …
              idx = int.tryParse(key);
            }
            if (idx != null && entry.value != null) {
              result[idx] = entry.value.toString();
            }
          }
        }

        return result.isEmpty ? _defaults : result;
      });
});

const _defaults = {0: 'sys_mint'};

// ── Write actions ─────────────────────────────────────────────────────────────
class ZoneConfigNotifier extends Notifier<void> {
  @override
  void build() {}

  Future<void> setZoneCount(int count) async {
    try {
      final uid = ref.read(currentUserProvider).uid;
      await FirebaseDatabase.instance
          .ref('${AppConstants.zoneConfig(uid)}/zone_count')
          .set(count.clamp(1, 2));
    } catch (e) {
      debugPrint('setZoneCount error: $e');
    }
  }

  // Uses "z$zoneIndex" keys to avoid Firebase array coercion.
  Future<void> assignPlantToZone(int zoneIndex, String plantId) async {
    try {
      final uid = ref.read(currentUserProvider).uid;
      await FirebaseDatabase.instance
          .ref('${AppConstants.zoneAssignments(uid)}/z$zoneIndex')
          .set(plantId);
    } catch (e) {
      debugPrint('assignPlantToZone error: $e');
    }
  }

  /// Seeds defaults on first signup.
  Future<void> seedDefaults() async {
    try {
      final uid = ref.read(currentUserProvider).uid;
      final snapshot = await FirebaseDatabase.instance
          .ref('${AppConstants.zoneConfig(uid)}/zone_count')
          .get();
      if (!snapshot.exists) {
        await FirebaseDatabase.instance
            .ref(AppConstants.zoneConfig(uid))
            .set({'zone_count': 1});
        await FirebaseDatabase.instance
            .ref(AppConstants.zoneAssignments(uid))
            .set({'z0': 'sys_mint'});
      }
    } catch (e) {
      debugPrint('seedDefaults error: $e');
    }
  }
}

final zoneConfigProvider =
    NotifierProvider<ZoneConfigNotifier, void>(ZoneConfigNotifier.new);
