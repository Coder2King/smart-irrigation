import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../constants/app_constants.dart';
import '../models/billing_daily_model.dart';
import '../screens/billing_model.dart';
import 'pdf_theme.dart';

/// Builds a PDF water bill for [yearMonth] (format "yyyy-MM") and opens the
/// platform share sheet so the user can save or email it. Works for the
/// in-progress current month too — totals are derived from [dailyEntries]
/// when [summary] hasn't been pushed yet.
Future<void> shareBillingPdf({
  required String yearMonth,
  required BillingModel? summary,
  required List<BillingDailyModel> dailyEntries,
}) async {
  final parts = yearMonth.split('-');
  final monthDt = DateTime(int.parse(parts[0]), int.parse(parts[1]));
  final monthLabel = DateFormat('MMMM yyyy').format(monthDt);

  final sortedDaily = [...dailyEntries]..sort((a, b) => a.date.compareTo(b.date));

  final totalLiters = summary?.litersTotal ?? sortedDaily.fold<double>(0.0, (s, d) => s + d.litersTotal);
  final totalCubic = summary?.cubicMeters ?? sortedDaily.fold<double>(0.0, (s, d) => s + d.cubicMeters);
  final totalBill = summary?.estimatedBill ?? sortedDaily.fold<double>(0.0, (s, d) => s + d.estimatedBill);

  final now = DateTime.now();
  final isCurrentMonth = yearMonth == DateFormat('yyyy-MM').format(now);

  final doc = pw.Document();

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      build: (context) => [
        aquoraHeader(
          title: 'Water Utility Bill',
          period: '$monthLabel${isCurrentMonth ? " (in progress)" : ""}',
          generatedAt: now,
        ),
        pw.SizedBox(height: 18),
        pdfSectionTitle('Summary'),
        pw.SizedBox(height: 10),
        pw.Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            pdfStatCard('Total Volume', '${totalLiters.toStringAsFixed(1)} L', accent: AquoraPdfColors.water),
            pdfStatCard('Cubic Meters', '${totalCubic.toStringAsFixed(3)} m³', accent: AquoraPdfColors.cyan),
            pdfStatCard('Estimated Bill', 'RM ${totalBill.toStringAsFixed(2)}', accent: AquoraPdfColors.sun),
            pdfStatCard('Tariff', 'RM ${AppConstants.kWaterTariff.toStringAsFixed(2)} / m³', accent: AquoraPdfColors.teal),
          ],
        ),
        pw.SizedBox(height: 20),
        pdfSectionTitle('Daily Breakdown'),
        pw.SizedBox(height: 10),
        if (sortedDaily.isEmpty)
          pw.Text('No daily records for this month yet.',
              style: const pw.TextStyle(fontSize: 9, color: AquoraPdfColors.muted))
        else
          pdfTable(
            headers: const ['Date', 'Liters', 'Cubic Meters', 'Est. Cost (RM)'],
            cellAlignments: const {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerRight,
              2: pw.Alignment.centerRight,
              3: pw.Alignment.centerRight,
            },
            rows: sortedDaily
                .map((d) => [
                      DateFormat('EEE, dd MMM').format(DateTime.parse(d.date)),
                      d.litersTotal.toStringAsFixed(1),
                      d.cubicMeters.toStringAsFixed(3),
                      d.estimatedBill.toStringAsFixed(2),
                    ])
                .toList(),
          ),
      ],
    ),
  );

  await Printing.sharePdf(
    bytes: await doc.save(),
    filename: 'water_bill_$yearMonth.pdf',
  );
}
