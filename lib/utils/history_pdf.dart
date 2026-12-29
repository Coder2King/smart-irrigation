import 'package:flutter/material.dart' show DateTimeRange;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models/watering_event_model.dart';
import 'pdf_theme.dart';

String _formatDuration(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes % 60;
  final s = d.inSeconds % 60;
  if (h > 0) return '${h}h ${m}m';
  if (m > 0) return '${m}m ${s}s';
  return '${s}s';
}

String _triggerLabel(String trigger) => switch (trigger) {
      'schedule' => 'Scheduled',
      'auto' => 'Auto',
      _ => 'Manual',
    };

String _timeRange(WateringEvent e) => e.ongoing
    ? '${DateFormat('HH:mm').format(e.startTime)} - now'
    : '${DateFormat('HH:mm').format(e.startTime)} - ${DateFormat('HH:mm').format(e.endTime)}';

/// Builds a PDF watering-history report for [range] and opens the platform
/// share sheet so the user can save or send it.
Future<void> shareHistoryPdf({
  required DateTimeRange range,
  required List<WateringEvent> events,
}) async {
  final now = DateTime.now();

  final totalVolume = events.fold<double>(0, (sum, e) => sum + e.volumeL);
  final totalDuration =
      events.fold<Duration>(Duration.zero, (sum, e) => sum + e.duration);
  final avgStart = events.isEmpty
      ? 0.0
      : events.map((e) => e.startMoisturePct).reduce((a, b) => a + b) / events.length;
  final avgEnd = events.isEmpty
      ? 0.0
      : events.map((e) => e.endMoisturePct).reduce((a, b) => a + b) / events.length;

  final doc = pw.Document();

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      build: (context) => [
        aquoraHeader(
          title: 'Watering History Report',
          period: '${DateFormat('dd MMM yyyy').format(range.start)}'
              ' - ${DateFormat('dd MMM yyyy').format(range.end)}',
          generatedAt: now,
        ),
        pw.SizedBox(height: 18),
        pdfSectionTitle('Summary'),
        pw.SizedBox(height: 10),
        pw.Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            pdfStatCard('Total Sessions', '${events.length}', accent: AquoraPdfColors.teal),
            pdfStatCard('Total Volume', '${totalVolume.toStringAsFixed(2)} L', accent: AquoraPdfColors.water),
            pdfStatCard('Total Duration', _formatDuration(totalDuration), accent: AquoraPdfColors.cyan),
            pdfStatCard('Avg Start Moisture', '${avgStart.toStringAsFixed(1)}%', accent: AquoraPdfColors.emerald),
            pdfStatCard('Avg End Moisture', '${avgEnd.toStringAsFixed(1)}%', accent: AquoraPdfColors.sun),
          ],
        ),
        pw.SizedBox(height: 20),
        pdfSectionTitle('Sessions'),
        pw.SizedBox(height: 10),
        if (events.isEmpty)
          pw.Text('No watering sessions recorded for this period.',
              style: const pw.TextStyle(fontSize: 9, color: AquoraPdfColors.muted))
        else
          pdfTable(
            headers: const ['Date', 'Time', 'Duration', 'Start %', 'End %', 'Volume (L)', 'Trigger'],
            cellAlignments: const {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.centerRight,
              3: pw.Alignment.centerRight,
              4: pw.Alignment.centerRight,
              5: pw.Alignment.centerRight,
              6: pw.Alignment.centerLeft,
            },
            rows: events
                .map((e) => [
                      DateFormat('dd MMM yyyy').format(e.startTime),
                      _timeRange(e),
                      _formatDuration(e.duration),
                      e.startMoisturePct.toStringAsFixed(1),
                      e.endMoisturePct.toStringAsFixed(1),
                      e.volumeL.toStringAsFixed(2),
                      e.ongoing ? '${_triggerLabel(e.trigger)} (ongoing)' : _triggerLabel(e.trigger),
                    ])
                .toList(),
          ),
      ],
    ),
  );

  await Printing.sharePdf(
    bytes: await doc.save(),
    filename: 'watering_history_${DateFormat('yyyyMMdd').format(range.start)}'
        '_${DateFormat('yyyyMMdd').format(range.end)}.pdf',
  );
}
