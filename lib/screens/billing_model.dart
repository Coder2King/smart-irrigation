class BillingModel {
  final String yearMonth;       // e.g. "2025-06"
  final double litersTotal;
  final double cubicMeters;
  final double estimatedBill;

  const BillingModel({
    required this.yearMonth,
    required this.litersTotal,
    required this.cubicMeters,
    required this.estimatedBill,
  });

  factory BillingModel.fromMap(String yearMonth, Map<dynamic, dynamic> map) {
    return BillingModel(
      yearMonth:     yearMonth,
      litersTotal:   (map['liters_total']   ?? 0).toDouble(),
      cubicMeters:   (map['cubic_meters']   ?? 0).toDouble(),
      estimatedBill: (map['estimated_bill'] ?? 0).toDouble(),
    );
  }
}