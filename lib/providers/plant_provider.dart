import 'package:firebase_database/firebase_database.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/plant_profile.dart';
import '../constants/app_constants.dart';
import 'auth_provider.dart';

// ── Stream: user plants merged with locked system defaults ────────────────────
final plantProvider = StreamProvider<List<PlantProfile>>((ref) {
  final user = ref.watch(currentUserProvider);
  final path = AppConstants.plants(user.uid);

  return FirebaseDatabase.instance.ref(path).onValue.map((event) {
    final rawData = event.snapshot.value;
    if (rawData == null) return PlantDefaults.presets;

    final data = rawData as Map<dynamic, dynamic>;
    final userPlants = data.entries
        .map((e) => PlantProfile.fromMap(
              e.key as String,
              e.value as Map<dynamic, dynamic>,
            ))
        .toList();

    return [...PlantDefaults.presets, ...userPlants];
  });
});

// ── CRUD actions ──────────────────────────────────────────────────────────────
class PlantActionNotifier extends Notifier<void> {
  @override
  void build() {}

  // Returns the Firebase-generated key on success, null on error.
  // Use the returned key (not the local profile.id) for zone assignments.
  Future<String?> addPlant(PlantProfile plant) async {
    try {
      final uid  = ref.read(currentUserProvider).uid;
      final ref_ = FirebaseDatabase.instance.ref(AppConstants.plants(uid)).push();
      await ref_.set(plant.toMap());
      return ref_.key; // actual Firebase push key, e.g. "-NxyzABC"
    } catch (_) {
      return null;
    }
  }

  Future<String?> deletePlant(String id) async {
    try {
      final uid = ref.read(currentUserProvider).uid;
      await FirebaseDatabase.instance
          .ref('${AppConstants.plants(uid)}/$id')
          .remove();
      return null;
    } catch (e) {
      return e.toString();
    }
  }

  Future<String?> updatePlant(PlantProfile plant) async {
    try {
      final uid = ref.read(currentUserProvider).uid;
      await FirebaseDatabase.instance
          .ref('${AppConstants.plants(uid)}/${plant.id}')
          .update(plant.toMap());
      return null;
    } catch (e) {
      return e.toString();
    }
  }
}

final plantActionProvider =
    NotifierProvider<PlantActionNotifier, void>(PlantActionNotifier.new);
