import 'package:flutter/material.dart';

// ── Plant Type with all display + preset data ─────────────────────────────────
enum PlantType { mint, basil, tomato, lettuce, pepper, orchid, cactus, herb, custom }

extension PlantTypeExt on PlantType {
  String get label {
    switch (this) {
      case PlantType.mint:    return 'Mint';
      case PlantType.basil:   return 'Basil';
      case PlantType.tomato:  return 'Tomato';
      case PlantType.lettuce: return 'Lettuce';
      case PlantType.pepper:  return 'Pepper';
      case PlantType.orchid:  return 'Orchid';
      case PlantType.cactus:  return 'Cactus';
      case PlantType.herb:    return 'Herb';
      case PlantType.custom:  return 'Custom';
    }
  }

  String get emoji {
    switch (this) {
      case PlantType.mint:    return '🌿';
      case PlantType.basil:   return '🌿';
      case PlantType.tomato:  return '🍅';
      case PlantType.lettuce: return '🥬';
      case PlantType.pepper:  return '🌶️';
      case PlantType.orchid:  return '🌸';
      case PlantType.cactus:  return '🌵';
      case PlantType.herb:    return '🌱';
      case PlantType.custom:  return '🪴';
    }
  }

  // Characteristic color for tinting
  Color get color {
    switch (this) {
      case PlantType.mint:    return const Color(0xFF26A69A);
      case PlantType.basil:   return const Color(0xFF66BB6A);
      case PlantType.tomato:  return const Color(0xFFEF5350);
      case PlantType.lettuce: return const Color(0xFF2E7D32);
      case PlantType.pepper:  return const Color(0xFFF57C00);
      case PlantType.orchid:  return const Color(0xFFAB47BC);
      case PlantType.cactus:  return const Color(0xFF8BC34A);
      case PlantType.herb:    return const Color(0xFF00BCD4);
      case PlantType.custom:  return const Color(0xFF52B788);
    }
  }

  // Watering algorithm presets
  double get defaultMinMoisture {
    switch (this) {
      case PlantType.mint:    return 50;
      case PlantType.basil:   return 45;
      case PlantType.tomato:  return 60;
      case PlantType.lettuce: return 55;
      case PlantType.pepper:  return 55;
      case PlantType.orchid:  return 45;
      case PlantType.cactus:  return 15;
      case PlantType.herb:    return 40;
      case PlantType.custom:  return 40;
    }
  }

  double get defaultTargetMoisture {
    switch (this) {
      case PlantType.mint:    return 65;
      case PlantType.basil:   return 60;
      case PlantType.tomato:  return 70;
      case PlantType.lettuce: return 72;
      case PlantType.pepper:  return 68;
      case PlantType.orchid:  return 60;
      case PlantType.cactus:  return 30;
      case PlantType.herb:    return 55;
      case PlantType.custom:  return 60;
    }
  }

  String get careNote {
    switch (this) {
      case PlantType.mint:    return 'Loves humidity. Keep roots consistently moist.';
      case PlantType.basil:   return 'Water when top soil is dry. Avoid overwatering.';
      case PlantType.tomato:  return 'Deep, infrequent watering promotes strong roots.';
      case PlantType.lettuce: return 'Shallow roots need consistent moisture.';
      case PlantType.pepper:  return 'Moderate watering. Allow slight drying between cycles.';
      case PlantType.orchid:  return 'Mist roots, avoid waterlogging at all costs.';
      case PlantType.cactus:  return 'Very drought tolerant. Water sparingly.';
      case PlantType.herb:    return 'Well-drained soil. Water when top inch is dry.';
      case PlantType.custom:  return 'Adjust thresholds for your specific plant needs.';
    }
  }
}

// ── Plant Profile Data Model ──────────────────────────────────────────────────
class PlantProfile {
  final String id;
  final String name;
  final PlantType plantType;
  final int zoneIndex;         // 0 = Zone 1, 1 = Zone 2
  final double minMoisture;    // trigger irrigation below this %
  final double targetMoisture; // stop irrigation at this %
  final bool isDefault;
  final String? notes;

  const PlantProfile({
    required this.id,
    required this.name,
    required this.plantType,
    required this.zoneIndex,
    required this.minMoisture,
    required this.targetMoisture,
    this.isDefault = false,
    this.notes,
  });

  factory PlantProfile.fromMap(String id, Map<dynamic, dynamic> map) {
    return PlantProfile(
      id:             id,
      name:           (map['name'] as String?) ?? 'Unknown Plant',
      plantType:      PlantType.values.firstWhere(
        (t) => t.name == (map['plant_type'] as String?),
        orElse: () => PlantType.custom,
      ),
      zoneIndex:      (map['zone_index'] as int?) ?? 0,
      minMoisture:    _d(map['min_moisture']) ?? 40,
      targetMoisture: _d(map['target_moisture']) ?? 60,
      notes:          map['notes'] as String?,
    );
  }

  static double? _d(dynamic v) {
    if (v == null) return null;
    if (v is double) return v;
    if (v is int) return v.toDouble();
    if (v is String) return double.tryParse(v);
    return null;
  }

  Map<String, dynamic> toMap() => {
    'name':             name,
    'plant_type':       plantType.name,
    'zone_index':       zoneIndex,
    'min_moisture':     minMoisture,
    'target_moisture':  targetMoisture,
    if (notes != null && notes!.isNotEmpty) 'notes': notes,
  };

  PlantProfile copyWith({
    String? name, PlantType? plantType, int? zoneIndex,
    double? minMoisture, double? targetMoisture, String? notes,
  }) => PlantProfile(
    id: id, isDefault: isDefault,
    name:           name ?? this.name,
    plantType:      plantType ?? this.plantType,
    zoneIndex:      zoneIndex ?? this.zoneIndex,
    minMoisture:    minMoisture ?? this.minMoisture,
    targetMoisture: targetMoisture ?? this.targetMoisture,
    notes:          notes ?? this.notes,
  );
}

// ── Locked system default profiles ───────────────────────────────────────────
class PlantDefaults {
  static const List<PlantProfile> presets = [
    PlantProfile(
      id: 'sys_mint', name: 'Mint Propagation',
      plantType: PlantType.mint, zoneIndex: 0,
      minMoisture: 50, targetMoisture: 65, isDefault: true,
      notes: 'Water propagation setup — keep roots submerged.',
    ),
    PlantProfile(
      id: 'sys_basil', name: 'Basil Indoor',
      plantType: PlantType.basil, zoneIndex: 1,
      minMoisture: 45, targetMoisture: 60, isDefault: true,
      notes: 'Indoor pot — morning watering preferred.',
    ),
  ];
}
