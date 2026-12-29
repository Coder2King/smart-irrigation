enum ScheduleType { time, volume, moisture }

class ScheduleModel {
  final String id;
  final int zone;
  final ScheduleType type;
  final String label;
  final bool isActive;

  // Scheduling
  final String? scheduledDate;     // "YYYY-MM-DD" — null means any day (recurring)
  final String? scheduledTime;     // "HH:mm" 24 h
  final int? durationMinutes;
  final List<int> repeatDays;      // 0 = Mon … 6 = Sun; empty = run once

  // Volume-based
  final double? targetLiters;

  // Moisture-based
  final double? targetMoisturePct;

  final int createdAt;

  const ScheduleModel({
    required this.id,
    required this.zone,
    required this.type,
    required this.label,
    required this.isActive,
    this.scheduledDate,
    this.scheduledTime,
    this.durationMinutes,
    this.repeatDays = const [],
    this.targetLiters,
    this.targetMoisturePct,
    required this.createdAt,
  });

  factory ScheduleModel.fromMap(String id, Map<dynamic, dynamic> map) {
    double? parseD(dynamic v) {
      if (v == null) return null;
      if (v is double) return v;
      if (v is int) return v.toDouble();
      if (v is String) return double.tryParse(v);
      return null;
    }

    return ScheduleModel(
      id: id,
      zone: (map['zone'] is int) ? map['zone'] as int : 1,
      type: ScheduleType.values.firstWhere(
        (e) => e.name == (map['type'] as String? ?? ''),
        orElse: () => ScheduleType.time,
      ),
      label:           (map['label'] as String?) ?? 'Schedule',
      isActive:        map['active'] is bool ? map['active'] as bool : true,
      scheduledDate:   map['scheduled_date'] as String?,
      scheduledTime:   map['scheduled_time'] as String?,
      durationMinutes: map['duration_minutes'] is int ? map['duration_minutes'] as int : null,
      repeatDays: (map['repeat_days'] as List?)
              ?.map((e) => e is int ? e : int.tryParse(e.toString()) ?? 0)
              .toList() ??
          const [],
      targetLiters:      parseD(map['target_liters']),
      targetMoisturePct: parseD(map['target_moisture']),
      createdAt:         (map['created_at'] as int?) ?? 0,
    );
  }

  Map<String, dynamic> toMap() => {
        'zone':    zone,
        'type':    type.name,
        'label':   label,
        'active':  isActive,
        if (scheduledDate   != null && scheduledDate!.isNotEmpty) 'scheduled_date': scheduledDate,
        if (scheduledTime   != null) 'scheduled_time':  scheduledTime,
        if (durationMinutes != null) 'duration_minutes': durationMinutes,
        'repeat_days': repeatDays,
        if (targetLiters      != null) 'target_liters':   targetLiters,
        if (targetMoisturePct != null) 'target_moisture': targetMoisturePct,
        'created_at': createdAt,
      };

  ScheduleModel copyWith({
    String? id,
    int? zone,
    ScheduleType? type,
    String? label,
    bool? isActive,
    String? scheduledDate,
    String? scheduledTime,
    int? durationMinutes,
    List<int>? repeatDays,
    double? targetLiters,
    double? targetMoisturePct,
    int? createdAt,
  }) =>
      ScheduleModel(
        id:                id                ?? this.id,
        zone:              zone              ?? this.zone,
        type:              type              ?? this.type,
        label:             label             ?? this.label,
        isActive:          isActive          ?? this.isActive,
        scheduledDate:     scheduledDate     ?? this.scheduledDate,
        scheduledTime:     scheduledTime     ?? this.scheduledTime,
        durationMinutes:   durationMinutes   ?? this.durationMinutes,
        repeatDays:        repeatDays        ?? this.repeatDays,
        targetLiters:      targetLiters      ?? this.targetLiters,
        targetMoisturePct: targetMoisturePct ?? this.targetMoisturePct,
        createdAt:         createdAt         ?? this.createdAt,
      );
}
