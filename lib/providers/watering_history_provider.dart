import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart' show DateTimeRange;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../constants/app_constants.dart';
import '../models/watering_event_model.dart';
import 'auth_provider.dart';

// ── Stream: watering-history events whose start time falls in [range] ────────
// A live stream (rather than a one-shot fetch) so an in-progress session
// (ongoing: true) appears the moment the pump turns on and its volume/
// duration keep updating in the UI while it runs.
final wateringHistoryProvider =
    StreamProvider.family<List<WateringEvent>, DateTimeRange>((ref, range) {
  final uid = ref.watch(currentUserProvider).uid;

  final startMs = range.start.millisecondsSinceEpoch;
  final endMs = range.end.millisecondsSinceEpoch;

  return FirebaseDatabase.instance
      .ref(AppConstants.wateringHistory(uid))
      .orderByChild('start_time')
      .startAt(startMs)
      .endAt(endMs)
      .onValue
      .map((event) {
    final value = event.snapshot.value;
    if (!event.snapshot.exists || value is! Map) return <WateringEvent>[];

    final events = value.values
        .whereType<Map>()
        .map((m) => WateringEvent.fromMap(m))
        .toList();

    events.sort((a, b) => b.startTime.compareTo(a.startTime));
    return events;
  });
});
