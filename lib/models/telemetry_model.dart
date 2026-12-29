import 'package:smart_irrigation/constants/app_constants.dart';

class TelemetryModel {
  final double soil1Pct;
  final double soil2Pct;
  final double flow1Lpm;
  final double flow2Lpm;
  final bool   pump1State;
  final bool   pump2State;
  final bool   pump1Timeout;
  final double tempC;
  final double humidityPct;
  final double? tankLevelPct;
  final double? tankLevelLiters;
  final int?    tankRaw;
  final int?    soilRaw;
  final double? xbeeRssiDbm;
  final int    timestamp;

  const TelemetryModel({
    required this.soil1Pct,
    required this.soil2Pct,
    required this.flow1Lpm,
    required this.flow2Lpm,
    required this.pump1State,
    required this.pump2State,
    this.pump1Timeout = false,
    this.tempC        = 0.0,
    this.humidityPct  = 0.0,
    this.tankLevelPct,
    this.tankLevelLiters,
    this.tankRaw,
    this.soilRaw,
    this.xbeeRssiDbm,
    required this.timestamp,
  });

  factory TelemetryModel.fromMap(Map<dynamic, dynamic> map) {
    // Robust parser: Safely handles integers, strings, and nulls from Firebase
    // This completely prevents the "stuck at 0" stream crash!
    double parseD(dynamic val) {
      if (val == null) return 0.0;
      if (val is int) return val.toDouble();
      if (val is double) return val;
      if (val is String) return double.tryParse(val) ?? 0.0;
      return 0.0;
    }

    bool parseB(dynamic val) {
      if (val == null) return false;
      if (val is bool) return val;
      if (val is int) return val == 1;
      if (val is String) return val.toLowerCase() == 'true';
      return false;
    }

    // YF-S401 sensors are rated 0–6 L/min — clamp any noise/spikes so every
    // screen (dashboard, analytics) shows a physically plausible value.
    double parseFlow(dynamic val) => parseD(val).clamp(0.0, AppConstants.kFlowMaxLpm);

    return TelemetryModel(
      soil1Pct:     parseD(map['soil1_pct']),
      soil2Pct:     parseD(map['soil2_pct']),
      flow1Lpm:     parseFlow(map['flow1_lpm']),
      flow2Lpm:     parseFlow(map['flow2_lpm']),
      pump1State:   parseB(map['pump1_state']),
      pump2State:   parseB(map['pump2_state']),
      pump1Timeout: parseB(map['pump1_timeout']),
      tempC:        parseD(map['temp_c']),
      humidityPct:  parseD(map['humidity_pct']),
      tankLevelPct:    map.containsKey('tank_level_pct') ? parseD(map['tank_level_pct']) : null,
      tankLevelLiters: map.containsKey('tank_level_liters') ? parseD(map['tank_level_liters']) : null,
      tankRaw:         map.containsKey('tank_raw') ? parseD(map['tank_raw']).round() : null,
      soilRaw:         map.containsKey('soil1_raw') ? parseD(map['soil1_raw']).round() : null,
      xbeeRssiDbm:     map.containsKey('xbee_rssi_dbm') ? parseD(map['xbee_rssi_dbm']) : null,
      timestamp:    (map['timestamp'] is int) ? map['timestamp'] as int : 0,
    );
  }

  // ── Freshness check ──────────────────────────────────────────────────────
  // Data is stale if the Firebase server timestamp is older than 30 seconds.
  // timestamp == 0 means the field hasn't been set yet — treat as unknown, not stale.
  bool get isStale {
    if (timestamp == 0) return false;
    return DateTime.now().millisecondsSinceEpoch - timestamp > 30000;
  }

  // ── Diagnostic flags (closed-loop verification) ──────────────────────────
  bool get isDryWell1  => pump1State && flow1Lpm < AppConstants.kDryWellThreshold;
  bool get isDryWell2  => pump2State && flow2Lpm < AppConstants.kDryWellThreshold;
  bool get isLeak1     => !pump1State && flow1Lpm > AppConstants.kLeakFlowThreshold;
  bool get isLeak2     => !pump2State && flow2Lpm > AppConstants.kLeakFlowThreshold;
  // Tank alerts: only fire when sensor data is present and level is actually low
  bool get isTankLow      => tankLevelPct != null && tankLevelPct! < AppConstants.kTankLowThreshold;
  bool get isTankCritical => tankLevelPct != null && tankLevelPct! < AppConstants.kTankCriticalThreshold;
  bool get hasAlert    => isDryWell1 || isDryWell2 || isLeak1 || isLeak2 || isTankLow || pump1Timeout;
}