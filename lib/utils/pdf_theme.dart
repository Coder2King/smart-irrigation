import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Shared Aquora brand palette for PDF reports — mirrors the in-app
/// teal/cyan highlight and surface colors from `AppColors`/`LightColors`.
class AquoraPdfColors {
  static const teal = PdfColor.fromInt(0xFF00695C);
  static const cyan = PdfColor.fromInt(0xFF00BCD4);
  static const water = PdfColor.fromInt(0xFF29B6F6);
  static const emerald = cyan;
  static const sun = PdfColor.fromInt(0xFFFFB300);
  static const warning = PdfColor.fromInt(0xFFFF8F00);
  static const critical = PdfColor.fromInt(0xFFEF5350);
  static const ink = PdfColor.fromInt(0xFF0D2137);
  static const muted = PdfColor.fromInt(0xFF4A7289);
  static const border = PdfColor.fromInt(0xFFCFE2EB);
  static const surface = PdfColor.fromInt(0xFFEEF4F7);
  static const zebra = PdfColor.fromInt(0xFFF2F8FB);
}

/// The Aquora wordmark badge: a cyan-to-teal gradient circle with a
/// hand-drawn white leaf/droplet shape.
pw.Widget aquoraMark({double size = 30}) {
  return pw.SizedBox(
    width: size,
    height: size,
    child: pw.Stack(
      children: [
        pw.Container(
          width: size,
          height: size,
          decoration: const pw.BoxDecoration(
            shape: pw.BoxShape.circle,
            gradient: pw.LinearGradient(
              begin: pw.Alignment.topLeft,
              end: pw.Alignment.bottomRight,
              colors: [AquoraPdfColors.cyan, AquoraPdfColors.teal],
            ),
          ),
        ),
        pw.Positioned.fill(
          child: pw.CustomPaint(
            size: PdfPoint(size, size),
            painter: (canvas, sz) {
              final w = sz.x, h = sz.y;
              canvas
                ..setFillColor(PdfColors.white)
                ..moveTo(w * 0.5, h * 0.78)
                ..curveTo(w * 0.85, h * 0.55, w * 0.74, h * 0.22, w * 0.5, h * 0.22)
                ..curveTo(w * 0.26, h * 0.22, w * 0.15, h * 0.55, w * 0.5, h * 0.78)
                ..fillPath();
            },
          ),
        ),
      ],
    ),
  );
}

/// Gradient banner used at the top of every Aquora PDF report — the
/// wordmark + report title on the left, period/generation metadata on
/// the right.
pw.Widget aquoraHeader({
  required String title,
  required String period,
  DateTime? generatedAt,
}) {
  return pw.Container(
    width: double.infinity,
    padding: const pw.EdgeInsets.fromLTRB(16, 14, 16, 14),
    decoration: pw.BoxDecoration(
      borderRadius: pw.BorderRadius.circular(10),
      gradient: const pw.LinearGradient(
        begin: pw.Alignment.centerLeft,
        end: pw.Alignment.centerRight,
        colors: [AquoraPdfColors.teal, AquoraPdfColors.cyan],
      ),
    ),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        aquoraMark(size: 32),
        pw.SizedBox(width: 12),
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            mainAxisSize: pw.MainAxisSize.min,
            children: [
              pw.Text(
                'AQUORA',
                style: pw.TextStyle(
                  color: PdfColors.white,
                  fontSize: 15,
                  fontWeight: pw.FontWeight.bold,
                  letterSpacing: 3,
                ),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                title,
                style: pw.TextStyle(
                  color: PdfColors.white,
                  fontSize: 11,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          mainAxisSize: pw.MainAxisSize.min,
          children: [
            pw.Text(
              period,
              style: pw.TextStyle(
                color: PdfColors.white,
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            if (generatedAt != null) ...[
              pw.SizedBox(height: 2),
              pw.Text(
                'Generated ${DateFormat('dd MMM yyyy, HH:mm').format(generatedAt)}',
                style: const pw.TextStyle(color: PdfColors.white, fontSize: 7),
              ),
            ],
          ],
        ),
      ],
    ),
  );
}

/// A small accent-colored section heading.
pw.Widget pdfSectionTitle(String text) {
  return pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.center,
    children: [
      pw.Container(
        width: 4,
        height: 14,
        decoration: pw.BoxDecoration(
          color: AquoraPdfColors.cyan,
          borderRadius: pw.BorderRadius.circular(2),
        ),
      ),
      pw.SizedBox(width: 6),
      pw.Text(
        text,
        style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: AquoraPdfColors.ink),
      ),
    ],
  );
}

/// A surface-tinted stat card with a colored left accent bar.
///
/// Uses a [pw.Stack] rather than a one-sided [pw.Border] because the `pdf`
/// package asserts that `borderRadius` can only be combined with a uniform
/// (all-sides-equal) border.
pw.Widget pdfStatCard(String label, String value, {PdfColor accent = AquoraPdfColors.teal}) {
  return pw.Stack(
    children: [
      pw.Container(
        padding: const pw.EdgeInsets.fromLTRB(10, 8, 14, 8),
        decoration: pw.BoxDecoration(
          color: AquoraPdfColors.surface,
          borderRadius: pw.BorderRadius.circular(8),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          mainAxisSize: pw.MainAxisSize.min,
          children: [
            pw.Text(label, style: pw.TextStyle(fontSize: 8, color: AquoraPdfColors.muted, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 3),
            pw.Text(value, style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: AquoraPdfColors.ink)),
          ],
        ),
      ),
      pw.Positioned(
        left: 0,
        top: 4,
        bottom: 4,
        child: pw.Container(width: 3, color: accent),
      ),
    ],
  );
}

/// A styled data table with a teal header row and zebra-striped body —
/// the shared look for every Aquora PDF report.
pw.Widget pdfTable({
  required List<String> headers,
  required List<List<String>> rows,
  Map<int, pw.Alignment> cellAlignments = const {},
  Map<int, pw.Alignment> headerAlignments = const {},
}) {
  return pw.TableHelper.fromTextArray(
    headers: headers,
    data: rows,
    border: const pw.TableBorder(
      top: pw.BorderSide(color: AquoraPdfColors.border),
      bottom: pw.BorderSide(color: AquoraPdfColors.border),
      horizontalInside: pw.BorderSide(color: AquoraPdfColors.border, width: 0.5),
    ),
    headerDecoration: const pw.BoxDecoration(color: AquoraPdfColors.teal),
    headerStyle: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
    headerPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 6),
    cellStyle: const pw.TextStyle(fontSize: 7.5, color: AquoraPdfColors.ink),
    cellPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
    oddRowDecoration: const pw.BoxDecoration(color: AquoraPdfColors.zebra),
    cellAlignments: cellAlignments,
    headerAlignments: headerAlignments,
  );
}
