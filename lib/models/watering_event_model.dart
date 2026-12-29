/// A single completed watering session, pushed by the ESP8266 gateway to
/// `users/{uid}/watering_history/{pushId}` on pump OFF.
class WateringEvent {
  final DateTime startTime;
  final DateTime endTime;
  final double durationS;
  final double startMoisturePct;
  final double endMoisturePct;
  final double volumeL;
  final String trigger; // 'schedule' | 'auto' | 'manual'
  final String? scheduleId;
  final bool ongoing;

  const WateringEvent({
    required this.startTime,
    required this.endTime,
    required this.durationS,
    required this.startMoisturePct,
    required this.endMoisturePct,
    required this.volumeL,
    required this.trigger,
    this.scheduleId,
    this.ongoing = false,
  });

  Duration get duration => Duration(milliseconds: (durationS * 1000).round());

  factory WateringEvent.fromMap(Map<dynamic, dynamic> map) {
    double parseD(dynamic val) {
      if (val == null) return 0.0;
      if (val is int) return val.toDouble();
      if (val is double) return val;
      if (val is String) return double.tryParse(val) ?? 0.0;
      return 0.0;
    }

    DateTime parseTime(dynamic val) {
      final ms = parseD(val).round();
      return DateTime.fromMillisecondsSinceEpoch(ms);
    }

    String? parseStr(dynamic val) => val is String ? val : null;

    bool parseB(dynamic val) {
      if (val == null) return false;
      if (val is bool) return val;
      if (val is int) return val == 1;
      if (val is String) return val.toLowerCase() == 'true';
      return false;
    }

    return WateringEvent(
      startTime: parseTime(map['start_time']),
      endTime: parseTime(map['end_time']),
      durationS: parseD(map['duration_s']),
      startMoisturePct: parseD(map['start_moisture_pct']),
      endMoisturePct: parseD(map['end_moisture_pct']),
      volumeL: parseD(map['volume_l']),
      trigger: parseStr(map['trigger']) ?? 'manual',
      scheduleId: parseStr(map['schedule_id']),
      ongoing: parseB(map['ongoing']),
    );
  }
}
