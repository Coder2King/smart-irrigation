import 'package:firebase_database/firebase_database.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/telemetry_model.dart';
import '../constants/app_constants.dart';
import 'auth_provider.dart';

final telemetryProvider = StreamProvider<TelemetryModel>((ref) {
  // keepAlive prevents Riverpod from disposing the subscription when the
  // dashboard is not the active tab — avoids a re-subscribe race on return.
  ref.keepAlive();

  final user = ref.watch(currentUserProvider);
  final path = AppConstants.telemetryLatest(user.uid);

  return FirebaseDatabase.instance.ref(path).onValue
      .where((event) => event.snapshot.value != null)
      .map((event) {
    final data = event.snapshot.value as Map<dynamic, dynamic>;
    return TelemetryModel.fromMap(data);
  });
});