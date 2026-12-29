import 'package:firebase_database/firebase_database.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:intl/intl.dart';
import '../screens/billing_model.dart';
import '../constants/app_constants.dart';
import 'auth_provider.dart';

// Month currently selected in the billing screen, e.g. "2025-06".
// Defaults to the current calendar month.
final selectedBillingMonthProvider = StateProvider<String>((ref) {
  return DateFormat('yyyy-MM').format(DateTime.now());
});

final billingProvider = StreamProvider<List<BillingModel>>((ref) {
  final user = ref.watch(currentUserProvider);


  final path = AppConstants.billingMonthly(user.uid);

  return FirebaseDatabase.instance.ref(path).onValue.map((event) {
    final rawData = event.snapshot.value;
    
    // Return an empty list instead of crashing if no bills exist yet
    if (rawData == null) return []; 
    
    final data = rawData as Map<dynamic, dynamic>;
    return data.entries
        .map((e) => BillingModel.fromMap(e.key as String, e.value as Map))
        .toList()
      ..sort((a, b) => b.yearMonth.compareTo(a.yearMonth)); 
  });
});