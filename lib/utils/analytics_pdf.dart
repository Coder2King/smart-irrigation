import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models/telemetry_model.dart';
import '../providers/telemetry_history_provider.dart';
import 'pdf_theme.dart';

const _rangeLabels = {
  TimeRange.day:   'Last 24 hours',
  TimeRange.week:  'Last 7 days',
  TimeRange.month: 'Last 30 days',
  TimeRange.all:   'All recorded data',
};

/// Builds a PDF telemetry report for [range] and opens the platform share
/// sheet so the user can save or send it.
Future<void> shareAnalyticsPdf({
  required TimeRange range,
  required List<TelemetryModel> history,
}) async {
  final now = DateTime.now();

  double avg(double Function(TelemetryModel) sel) => history.isEmpty
      ? 0
      : history.map(sel).reduce((a, b) => a + b) / history.length;

  final tankValues = history.map((t) => t.tankLevelPct).whereType<double>().toList();
  final minTank = tankValues.isEmpty ? null : tankValues.reduce((a, b) => a < b ? a : b);
  final maxTank = tankValues.isEmpty ? null : tankValues.reduce((a, b) => a > b ? a : b);

  // Sample rows so the table stays a reasonable length for large ranges.
  const maxRows = 300;
  final step = history.length <= maxRows ? 1 : (history.length / maxRows).ceil();
  final sampled = [for (int i = 0; i < history.length; i += step) history[i]];

  final doc = pw.Document();

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      build: (context) => [
        aquoraHeader(
          title: 'Telemetry Report',
          period: _rangeLabels[range] ?? '',
          generatedAt: now,
        ),
        pw.SizedBox(height: 18),
        pdfSectionTitle('Summary'),
        pw.SizedBox(height: 10),
        pw.Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            pdfStatCard('Total Readings', '${history.length}', accent: AquoraPdfColors.teal),
            pdfStatCard('Avg Soil', '${avg((t) => t.soil1Pct).toStringAsFixed(1)}%', accent: AquoraPdfColors.emerald),
            pdfStatCard('Avg Flow', '${avg((t) => t.flow1Lpm).toStringAsFixed(2)} L/m', accent: AquoraPdfColors.water),
            pdfStatCard('Avg Temp', '${avg((t) => t.tempC).toStringAsFixed(1)}°C', accent: AquoraPdfColors.sun),
            pdfStatCard('Avg Humidity', '${avg((t) => t.humidityPct).toStringAsFixed(1)}%', accent: AquoraPdfColors.cyan),
            if (minTank != null && maxTank != null)
              pdfStatCard('Tank Range', '${minTank.toStringAsFixed(0)}% - ${maxTank.toStringAsFixed(0)}%', accent: AquoraPdfColors.teal),
          ],
        ),
        pw.SizedBox(height: 20),
        pdfSectionTitle('Sensor Readings'),
        pw.SizedBox(height: 10),
        if (sampled.isEmpty)
          pw.Text('No telemetry recorded for this period.',
              style: const pw.TextStyle(fontSize: 9, color: AquoraPdfColors.muted))
        else
          pdfTable(
            headers: const [
              'Time', 'Soil %', 'Flow L/m', 'Pump', 'Temp °C', 'Humidity %', 'Tank %',
            ],
            cellAlignments: {
              0: pw.Alignment.centerLeft,
              for (int i = 1; i < 7; i++) i: pw.Alignment.centerRight,
            },
            rows: sampled
                .map((t) => [
                      DateFormat('dd MMM HH:mm').format(DateTime.fromMillisecondsSinceEpoch(t.timestamp)),
                      t.soil1Pct.toStringAsFixed(1),
                      t.flow1Lpm.toStringAsFixed(2),
                      t.pump1State ? 'ON' : 'OFF',
                      t.tempC.toStringAsFixed(1),
                      t.humidityPct.toStringAsFixed(1),
                      t.tankLevelPct?.toStringAsFixed(0) ?? 'N/A',
                    ])
                .toList(),
          ),
      ],
    ),
  );

  await Printing.sharePdf(
    bytes: await doc.save(),
    filename: 'telemetry_report_${range.name}_${DateFormat('yyyyMMdd').format(now)}.pdf',
  );
}
