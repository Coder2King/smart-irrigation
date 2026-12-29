import 'dart:convert';

import 'package:firebase_database/firebase_database.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../constants/app_constants.dart';
import '../models/weather_model.dart';
import 'auth_provider.dart';

// ── Stream: reads the farm's configured lat/lon/label from Firebase ──────────
final farmLocationProvider = StreamProvider<FarmLocation?>((ref) {
  final uid = ref.watch(currentUserProvider).uid;

  return FirebaseDatabase.instance
      .ref(AppConstants.farmLocation(uid))
      .onValue
      .map((event) {
        final raw = event.snapshot.value;
        if (raw == null || raw is! Map) return null;

        final map = raw;
        final lat = (map['lat'] as num?)?.toDouble();
        final lon = (map['lon'] as num?)?.toDouble();
        if (lat == null || lon == null) return null;

        return (lat: lat, lon: lon, label: map['label'] as String? ?? '');
      });
});

// ── Future: fetches today's forecast for the configured location ────────────
final weatherForecastProvider = FutureProvider<WeatherForecast?>((ref) async {
  final location = await ref.watch(farmLocationProvider.future);
  if (location == null) return null;

  final uri = Uri.parse(
    'https://api.open-meteo.com/v1/forecast'
    '?latitude=${location.lat}&longitude=${location.lon}'
    '&current_weather=true'
    '&daily=precipitation_probability_max,precipitation_sum,weathercode'
    '&timezone=auto',
  );

  final response = await http.get(uri);
  if (response.statusCode != 200) {
    throw Exception('Open-Meteo request failed (${response.statusCode})');
  }

  final json = jsonDecode(response.body) as Map<String, dynamic>;
  return WeatherForecast.fromOpenMeteo(json);
});

// ── Write: persists the farm location ────────────────────────────────────────
class FarmLocationNotifier extends Notifier<void> {
  @override
  void build() {}

  Future<void> setLocation({
    required double lat,
    required double lon,
    required String label,
  }) async {
    final uid = ref.read(currentUserProvider).uid;
    await FirebaseDatabase.instance
        .ref(AppConstants.farmLocation(uid))
        .set({'lat': lat, 'lon': lon, 'label': label.trim()});
  }
}

final farmLocationNotifierProvider =
    NotifierProvider<FarmLocationNotifier, void>(FarmLocationNotifier.new);
