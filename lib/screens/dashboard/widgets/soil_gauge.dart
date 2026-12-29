import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../theme/app_theme.dart';
import '../../../providers/theme_provider.dart';

class OrganicGauge extends ConsumerWidget {
  final double percent;
  final String title;
  
  const OrganicGauge({super.key, required this.percent, required this.title});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = ref.watch(isDarkModeProvider);
    final textPri = isDark ? DarkColors.textPrimary : LightColors.textPrimary;
    final textMut = isDark ? DarkColors.textMuted : LightColors.textMuted;
    final hi = isDark ? DarkColors.highlight : LightColors.highlight;
    final trackColor = isDark ? DarkColors.surfaceElevated : LightColors.border;

    return SizedBox(
      height: 160,
      width: 160,
      child: Stack(
        alignment: Alignment.center,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: percent),
            duration: const Duration(milliseconds: 2000),
            curve: Curves.elasticOut, // Gives a slight organic "bounce" when filling
            builder: (context, value, child) {
              return CustomPaint(
                size: const Size(160, 160),
                painter: _OrganicGaugePainter(percent: value, color: hi, trackColor: trackColor),
              );
            },
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${percent.toStringAsFixed(0)}%', 
                style: TextStyle(color: textPri, fontSize: 36, fontWeight: FontWeight.w900, letterSpacing: -1.5)
              ),
              const SizedBox(height: 2),
              Text(
                title.toUpperCase(), 
                style: TextStyle(color: textMut, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 2)
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OrganicGaugePainter extends CustomPainter {
  final double percent;
  final Color color;
  final Color trackColor;

  _OrganicGaugePainter({required this.percent, required this.color, required this.trackColor});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    const startAngle = pi * 0.75;
    const sweepAngle = pi * 1.5;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 18 // Thicker, softer track
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(Rect.fromCircle(center: center, radius: radius), startAngle, sweepAngle, false, trackPaint);

    if (percent <= 0) return;

    final currentSweep = sweepAngle * (percent / 100).clamp(0.0, 1.0);
    final rect = Rect.fromCircle(center: center, radius: radius);
    
    final gradient = SweepGradient(
      center: Alignment.center,
      startAngle: startAngle,
      endAngle: startAngle + sweepAngle,
      colors: [color.withValues(alpha:0.3), color],
      stops: const [0.0, 1.0],
    );

    final progressPaint = Paint()
      ..shader = gradient.createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 18
      ..strokeCap = StrokeCap.round;
    
    canvas.drawArc(rect, startAngle, currentSweep, false, progressPaint);
  }

  @override
  bool shouldRepaint(covariant _OrganicGaugePainter oldDelegate) => oldDelegate.percent != percent;
}