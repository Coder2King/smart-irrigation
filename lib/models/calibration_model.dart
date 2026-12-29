import 'dart:math' as math;

/// Tank/flow/RSSI calibration data, written by the in-app calibration
/// wizards (Settings -> Sensor Calibration) and polled by the ESP8266
/// gateway from `users/{uid}/config/calibration`.
class TankCalibrationPoint {
  final int raw;
  final double liters;

  const TankCalibrationPoint({required this.raw, required this.liters});

  Map<String, dynamic> toMap() => {'raw': raw, 'liters': liters};

  factory TankCalibrationPoint.fromMap(Map<dynamic, dynamic> map) {
    return TankCalibrationPoint(
      raw: (map['raw'] as num?)?.toInt() ?? 0,
      liters: (map['liters'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class TankCalibration {
  final List<TankCalibrationPoint> points;
  final double capacityLiters;

  const TankCalibration({required this.points, required this.capacityLiters});

  static const empty = TankCalibration(points: [], capacityLiters: 0);

  bool get isCalibrated => points.length >= 2 && capacityLiters > 0;

  /// Piecewise-linear interpolation over [points] (sorted ascending by raw),
  /// mirroring the gateway firmware's `tankPctFromRaw()`.
  double litersForRaw(int raw) {
    if (!isCalibrated) return 0.0;

    final first = points.first;
    final last = points.last;
    if (raw <= first.raw) return first.liters.clamp(0.0, capacityLiters);
    if (raw >= last.raw) return last.liters.clamp(0.0, capacityLiters);

    for (var i = 0; i < points.length - 1; i++) {
      final p0 = points[i];
      final p1 = points[i + 1];
      if (raw >= p0.raw && raw <= p1.raw) {
        final t = (p1.raw == p0.raw) ? 0.0 : (raw - p0.raw) / (p1.raw - p0.raw);
        return (p0.liters + t * (p1.liters - p0.liters)).clamp(0.0, capacityLiters);
      }
    }
    return last.liters.clamp(0.0, capacityLiters);
  }

  double pctForRaw(int raw) {
    if (!isCalibrated) return 0.0;
    return (litersForRaw(raw) / capacityLiters) * 100.0;
  }

  Map<String, dynamic> toMap() => {
        'capacity_l': capacityLiters,
        'points': points.map((p) => p.toMap()).toList(),
      };

  factory TankCalibration.fromMap(Map<dynamic, dynamic>? map) {
    if (map == null) return empty;

    final rawPoints = map['points'];
    final pts = <TankCalibrationPoint>[];
    if (rawPoints is List) {
      for (final p in rawPoints) {
        if (p is Map) pts.add(TankCalibrationPoint.fromMap(p));
      }
    } else if (rawPoints is Map) {
      // Firebase may serialize a list-like node as a map of string indices.
      final keys = rawPoints.keys.toList()
        ..sort((a, b) => a.toString().compareTo(b.toString()));
      for (final k in keys) {
        final p = rawPoints[k];
        if (p is Map) pts.add(TankCalibrationPoint.fromMap(p));
      }
    }
    pts.sort((a, b) => a.raw.compareTo(b.raw));

    return TankCalibration(
      points: pts,
      capacityLiters: (map['capacity_l'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class FlowCalibration {
  final double pulsesPerLitre;

  const FlowCalibration({required this.pulsesPerLitre});

  static const empty = FlowCalibration(pulsesPerLitre: 0);

  bool get isCalibrated => pulsesPerLitre > 0;

  Map<String, dynamic> toMap() => {'pulses_per_litre': pulsesPerLitre};

  factory FlowCalibration.fromMap(Map<dynamic, dynamic>? map) {
    if (map == null) return empty;
    return FlowCalibration(
      pulsesPerLitre: (map['pulses_per_litre'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

/// Two-point dry/wet calibration for the capacitive soil moisture sensor,
/// mirroring the ESP32's onboard SOIL_RAW_DRY/SOIL_RAW_WET map() but
/// app-calibratable (no reflash needed).
class SoilCalibration {
  final int dryRaw;
  final int wetRaw;

  const SoilCalibration({required this.dryRaw, required this.wetRaw});

  static const empty = SoilCalibration(dryRaw: 0, wetRaw: 0);

  bool get isCalibrated => dryRaw != wetRaw;

  /// Linear interpolation between [dryRaw] (0%) and [wetRaw] (100%), clamped
  /// to 0-100. Works regardless of whether the sensor's raw values increase
  /// or decrease with moisture.
  double pctForRaw(int raw) {
    if (!isCalibrated) return 0.0;
    final pct = (raw - dryRaw) / (wetRaw - dryRaw) * 100.0;
    return pct.clamp(0.0, 100.0);
  }

  Map<String, dynamic> toMap() => {'dry_raw': dryRaw, 'wet_raw': wetRaw};

  factory SoilCalibration.fromMap(Map<dynamic, dynamic>? map) {
    if (map == null) return empty;
    return SoilCalibration(
      dryRaw: (map['dry_raw'] as num?)?.toInt() ?? 0,
      wetRaw: (map['wet_raw'] as num?)?.toInt() ?? 0,
    );
  }
}

/// One-point reference used to convert XBee RSSI (dBm) into an estimated
/// distance via a log-distance path-loss model.
class RssiReference {
  final double rssiDbm;
  final double distanceM;

  const RssiReference({required this.rssiDbm, required this.distanceM});

  static const empty = RssiReference(rssiDbm: 0, distanceM: 0);

  // Typical RSSI for an XBee 802.15.4 link at ~1 m, used as the reference
  // point until the user runs the "Calibrate" action with a known distance.
  static const _defaultRssiDbm = -40.0;
  static const _defaultDistanceM = 1.0;

  // Empirical path-loss exponent for an indoor/greenhouse environment.
  static const _pathLossExponent = 2.5;

  bool get isCalibrated => distanceM > 0;

  /// Estimated distance (metres) for a live RSSI reading, via a
  /// log-distance path-loss model anchored at this reference point (or a
  /// sensible default if not yet calibrated).
  double estimateDistanceM(double liveRssiDbm) {
    final refRssi = isCalibrated ? rssiDbm : _defaultRssiDbm;
    final refDist = isCalibrated ? distanceM : _defaultDistanceM;
    final exponent = (refRssi - liveRssiDbm) / (10 * _pathLossExponent);
    return refDist * math.pow(10, exponent).toDouble();
  }

  Map<String, dynamic> toMap() => {'rssi_dbm': rssiDbm, 'distance_m': distanceM};

  factory RssiReference.fromMap(Map<dynamic, dynamic>? map) {
    if (map == null) return empty;
    return RssiReference(
      rssiDbm: (map['rssi_dbm'] as num?)?.toDouble() ?? 0.0,
      distanceM: (map['distance_m'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class CalibrationModel {
  final TankCalibration tank;
  final FlowCalibration flow1;
  final SoilCalibration soil1;
  final RssiReference rssiRef;

  const CalibrationModel({
    required this.tank,
    required this.flow1,
    required this.soil1,
    required this.rssiRef,
  });

  static const empty = CalibrationModel(
    tank: TankCalibration.empty,
    flow1: FlowCalibration.empty,
    soil1: SoilCalibration.empty,
    rssiRef: RssiReference.empty,
  );

  factory CalibrationModel.fromMap(Map<dynamic, dynamic>? map) {
    if (map == null) return empty;
    return CalibrationModel(
      tank: TankCalibration.fromMap(map['tank'] as Map?),
      flow1: FlowCalibration.fromMap(map['flow1'] as Map?),
      soil1: SoilCalibration.fromMap(map['soil1'] as Map?),
      rssiRef: RssiReference.fromMap(map['rssi_ref'] as Map?),
    );
  }
}
