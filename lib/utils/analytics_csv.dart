import 'dart:io';

import 'package:csv/csv.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/telemetry_model.dart';
import '../providers/telemetry_history_provider.dart';

/// Exports raw telemetry [history] for [range] as a CSV file and opens the
/// platform share sheet so the user can save or send it.
Future<void> shareAnalyticsCsv({
  required TimeRange range,
  required List<TelemetryModel> history,
}) async {
  final rows = <List<dynamic>>[
    [
      'timestamp_iso', 'timestamp_ms', 'soil1_pct', 'soil2_pct',
      'flow1_lpm', 'flow2_lpm', 'pump1_state', 'pump2_state',
      'temp_c', 'humidity_pct', 'tank_level_pct',
    ],
    ...history.map((t) => [
          DateTime.fromMillisecondsSinceEpoch(t.timestamp).toIso8601String(),
          t.timestamp,
          t.soil1Pct,
          t.soil2Pct,
          t.flow1Lpm,
          t.flow2Lpm,
          t.pump1State,
          t.pump2State,
          t.tempC,
          t.humidityPct,
          t.tankLevelPct ?? '',
        ]),
  ];

  final csvString = const CsvEncoder(lineDelimiter: '\n').convert(rows);

  final dir = await getTemporaryDirectory();
  final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
  final file = File('${dir.path}/telemetry_${range.name}_$stamp.csv');
  await file.writeAsString(csvString);

  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path)],
      subject: 'Telemetry data export (${range.name})',
    ),
  );
}
