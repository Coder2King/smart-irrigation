class BillingDailyModel {
  final String date;            // e.g. "2025-06-09"
  final double litersTotal;
  final double cubicMeters;
  final double estimatedBill;

  const BillingDailyModel({
    required this.date,
    required this.litersTotal,
    required this.cubicMeters,
    required this.estimatedBill,
  });

  factory BillingDailyModel.fromMap(String date, Map<dynamic, dynamic> map) {
    return BillingDailyModel(
      date:          date,
      litersTotal:   (map['liters_total']   ?? 0).toDouble(),
      cubicMeters:   (map['cubic_meters']   ?? 0).toDouble(),
      estimatedBill: (map['estimated_bill'] ?? 0).toDouble(),
    );
  }

  // "2025-06-09" -> "2025-06"
  String get yearMonth => date.substring(0, 7);
}
