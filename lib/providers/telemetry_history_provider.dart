import 'package:firebase_database/firebase_database.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import '../models/telemetry_model.dart';
import '../constants/app_constants.dart';
import 'auth_provider.dart';

enum TimeRange { day, week, month, all }

final timeRangeProvider = StateProvider<TimeRange>((ref) => TimeRange.day);

/// Restricts analytics charts to samples whose local hour-of-day falls in a
/// given band, independent of the calendar [TimeRange].
enum TimeOfDayFilter { all, morning, afternoon, evening, night }

final timeOfDayFilterProvider = StateProvider<TimeOfDayFilter>((ref) => TimeOfDayFilter.all);

final telemetryHistoryProvider = StreamProvider<List<TelemetryModel>>((ref) {
  ref.keepAlive();
  final user  = ref.watch(currentUserProvider);
  final range = ref.watch(timeRangeProvider);
  final path  = AppConstants.telemetryHistory(user.uid);

  final now = DateTime.now();

  // Calendar-aligned cutoffs (local time) so each range "resets" at a fixed
  // boundary (midnight / Monday / the 1st) instead of sliding with the
  // current time. limitToLast is sized generously for ~1 history entry/min
  // (HISTORY_INTERVAL_MS) so a full period fits even mid-period.
  final int cutoffMs;
  final int fetchLimit;
  switch (range) {
    case TimeRange.day:
      cutoffMs = DateTime(now.year, now.month, now.day).millisecondsSinceEpoch;
      fetchLimit = 1500; // ~24h
      break;
    case TimeRange.week:
      final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));
      cutoffMs = monday.millisecondsSinceEpoch;
      fetchLimit = 10500; // ~7 days
      break;
    case TimeRange.month:
      cutoffMs = DateTime(now.year, now.month, 1).millisecondsSinceEpoch;
      fetchLimit = 45000; // ~31 days
      break;
    case TimeRange.all:
      cutoffMs = 0;
      fetchLimit = 500;
      break;
  }

  Query query = FirebaseDatabase.instance
      .ref(path)
      .orderByChild('timestamp');
  if (cutoffMs > 0) query = query.startAt(cutoffMs);

  return query.limitToLast(fetchLimit).onValue.map((event) {
    final rawData = event.snapshot.value;
    if (rawData == null) return [];
    final data = rawData as Map<dynamic, dynamic>;
    return data.entries
        .map((e) => TelemetryModel.fromMap(e.value as Map<dynamic, dynamic>))
        .toList()
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
  });
});
