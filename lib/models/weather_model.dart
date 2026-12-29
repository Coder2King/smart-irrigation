import 'package:flutter/material.dart';

/// The farm's configured coordinates, used to fetch weather forecasts.
typedef FarmLocation = ({double lat, double lon, String label});

/// Snapshot of an Open-Meteo forecast for the farm's configured location.
class WeatherForecast {
  final double currentTempC;
  final int weatherCode;
  final double todayRainProbabilityPct;
  final double todayRainSumMm;
  final DateTime fetchedAt;

  const WeatherForecast({
    required this.currentTempC,
    required this.weatherCode,
    required this.todayRainProbabilityPct,
    required this.todayRainSumMm,
    required this.fetchedAt,
  });

  factory WeatherForecast.fromOpenMeteo(Map<String, dynamic> json) {
    final current = json['current_weather'] as Map<String, dynamic>?;
    final daily = json['daily'] as Map<String, dynamic>?;

    double firstDouble(List<dynamic>? list) =>
        (list != null && list.isNotEmpty) ? (list[0] as num).toDouble() : 0.0;

    return WeatherForecast(
      currentTempC: (current?['temperature'] as num?)?.toDouble() ?? 0.0,
      weatherCode: (current?['weathercode'] as num?)?.toInt() ?? 0,
      todayRainProbabilityPct:
          firstDouble(daily?['precipitation_probability_max'] as List<dynamic>?),
      todayRainSumMm: firstDouble(daily?['precipitation_sum'] as List<dynamic>?),
      fetchedAt: DateTime.now(),
    );
  }
}

/// Maps WMO weather codes (used by Open-Meteo) to an icon + short label.
class WeatherCodeInfo {
  final IconData icon;
  final String label;
  const WeatherCodeInfo(this.icon, this.label);
}

WeatherCodeInfo weatherCodeInfo(int code) {
  if (code == 0) return const WeatherCodeInfo(Icons.wb_sunny_rounded, 'Clear sky');
  if (code <= 2) return const WeatherCodeInfo(Icons.wb_cloudy_rounded, 'Partly cloudy');
  if (code == 3) return const WeatherCodeInfo(Icons.cloud_rounded, 'Overcast');
  if (code == 45 || code == 48) return const WeatherCodeInfo(Icons.foggy, 'Fog');
  if (code >= 51 && code <= 57) return const WeatherCodeInfo(Icons.grain_rounded, 'Drizzle');
  if (code >= 61 && code <= 67) return const WeatherCodeInfo(Icons.water_drop_rounded, 'Rain');
  if (code >= 71 && code <= 77) return const WeatherCodeInfo(Icons.ac_unit_rounded, 'Snow');
  if (code >= 80 && code <= 82) return const WeatherCodeInfo(Icons.water_drop_rounded, 'Rain showers');
  if (code == 85 || code == 86) return const WeatherCodeInfo(Icons.ac_unit_rounded, 'Snow showers');
  if (code >= 95) return const WeatherCodeInfo(Icons.thunderstorm_rounded, 'Thunderstorm');
  return const WeatherCodeInfo(Icons.cloud_rounded, 'Unknown');
}
