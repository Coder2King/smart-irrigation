import 'package:firebase_database/firebase_database.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../constants/app_constants.dart';
import '../models/calibration_model.dart';
import 'auth_provider.dart';

// ── Stream: reads tank/flow/RSSI calibration from Firebase ───────────────────
final calibrationProvider = StreamProvider<CalibrationModel>((ref) {
  final uid = ref.watch(currentUserProvider).uid;

  return FirebaseDatabase.instance
      .ref(AppConstants.calibration(uid))
      .onValue
      .map((event) {
        final raw = event.snapshot.value;
        if (raw == null || raw is! Map) return CalibrationModel.empty;
        return CalibrationModel.fromMap(raw);
      });
});

// ── Write: persists calibration data from the in-app wizards ─────────────────
class CalibrationNotifier extends Notifier<void> {
  @override
  void build() {}

  Future<void> saveTankCalibration(TankCalibration calibration) async {
    final uid = ref.read(currentUserProvider).uid;
    await FirebaseDatabase.instance
        .ref('${AppConstants.calibration(uid)}/tank')
        .set(calibration.toMap());
  }

  Future<void> saveFlowCalibration(FlowCalibration calibration) async {
    final uid = ref.read(currentUserProvider).uid;
    await FirebaseDatabase.instance
        .ref('${AppConstants.calibration(uid)}/flow1')
        .set(calibration.toMap());
  }

  Future<void> saveSoilCalibration(SoilCalibration calibration) async {
    final uid = ref.read(currentUserProvider).uid;
    await FirebaseDatabase.instance
        .ref('${AppConstants.calibration(uid)}/soil1')
        .set(calibration.toMap());
  }

  Future<void> saveRssiReference(RssiReference reference) async {
    final uid = ref.read(currentUserProvider).uid;
    await FirebaseDatabase.instance
        .ref('${AppConstants.calibration(uid)}/rssi_ref')
        .set(reference.toMap());
  }
}

final calibrationNotifierProvider =
    NotifierProvider<CalibrationNotifier, void>(CalibrationNotifier.new);
