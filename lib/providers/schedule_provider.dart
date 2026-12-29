import 'package:firebase_database/firebase_database.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../constants/app_constants.dart';
import '../models/schedule_model.dart';
import 'auth_provider.dart';

final scheduleProvider = StreamProvider<List<ScheduleModel>>((ref) {
  final uid   = ref.watch(currentUserProvider).uid;
  final dbRef = FirebaseDatabase.instance.ref(AppConstants.schedules(uid));

  return dbRef.onValue.map((event) {
    final snap = event.snapshot;
    if (!snap.exists || snap.value == null) return <ScheduleModel>[];
    final data = snap.value as Map<dynamic, dynamic>;
    return data.entries
        .map((e) => ScheduleModel.fromMap(
            e.key as String, e.value as Map<dynamic, dynamic>))
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  });
});

class ScheduleNotifier extends Notifier<void> {
  @override
  void build() {}

  Future<void> addSchedule(ScheduleModel schedule) async {
    final uid    = ref.read(currentUserProvider).uid;
    final dbRef  = FirebaseDatabase.instance.ref(AppConstants.schedules(uid));
    final newRef = dbRef.push();
    await newRef.set(schedule.copyWith(id: newRef.key!).toMap());
  }

  Future<void> updateSchedule(ScheduleModel schedule) async {
    final uid = ref.read(currentUserProvider).uid;
    await FirebaseDatabase.instance
        .ref('${AppConstants.schedules(uid)}/${schedule.id}')
        .set(schedule.toMap());
  }

  Future<void> deleteSchedule(String id) async {
    final uid = ref.read(currentUserProvider).uid;
    await FirebaseDatabase.instance
        .ref('${AppConstants.schedules(uid)}/$id')
        .remove();
  }

  Future<void> toggleActive(ScheduleModel schedule) async {
    final uid = ref.read(currentUserProvider).uid;
    await FirebaseDatabase.instance
        .ref('${AppConstants.schedules(uid)}/${schedule.id}/active')
        .set(!schedule.isActive);
  }
}

final scheduleNotifierProvider =
    NotifierProvider<ScheduleNotifier, void>(ScheduleNotifier.new);
