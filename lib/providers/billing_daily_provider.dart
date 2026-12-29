import 'package:firebase_database/firebase_database.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/billing_daily_model.dart';
import '../constants/app_constants.dart';
import 'auth_provider.dart';

final billingDailyProvider = StreamProvider<List<BillingDailyModel>>((ref) {
  final user = ref.watch(currentUserProvider);

  final path = AppConstants.billingDaily(user.uid);

  return FirebaseDatabase.instance.ref(path).onValue.map((event) {
    final rawData = event.snapshot.value;

    // Return an empty list instead of crashing if no daily entries exist yet
    if (rawData == null) return [];

    final data = rawData as Map<dynamic, dynamic>;
    return data.entries
        .map((e) => BillingDailyModel.fromMap(e.key as String, e.value as Map))
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  });
});
