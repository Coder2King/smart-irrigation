import 'package:flutter/material.dart';
import '../../../models/telemetry_model.dart';
import '../../../theme/app_theme.dart';

class AlertBanner extends StatelessWidget {
  final TelemetryModel telemetry;
  final bool isDark;
  const AlertBanner({super.key, required this.telemetry, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final messages = <_Alert>[];

    if (telemetry.pump1Timeout)  messages.add(_Alert(Icons.timer_off_rounded,         'Pump 1 safety-stopped after running too long — check the soil sensor reading and wiring'));
    if (telemetry.isDryWell1)    messages.add(_Alert(Icons.invert_colors_off_rounded, 'Pump 1 ON but no flow — possible dry well or pipe fault'));
    if (telemetry.isDryWell2)    messages.add(_Alert(Icons.invert_colors_off_rounded, 'Pump 2 ON but no flow — possible dry well or pipe fault'));
    if (telemetry.isLeak1)       messages.add(_Alert(Icons.warning_amber_rounded,     'Pump 1 OFF but flow detected — possible pipe leak'));
    if (telemetry.isLeak2)       messages.add(_Alert(Icons.warning_amber_rounded,     'Pump 2 OFF but flow detected — possible pipe leak'));
    if (telemetry.isTankCritical) {
      messages.add(_Alert(Icons.water_rounded, 'Water tank critically low (${telemetry.tankLevelPct!.toStringAsFixed(0)}%) — refill immediately'));
    } else if (telemetry.isTankLow) {
      messages.add(_Alert(Icons.water_rounded, 'Water tank running low (${telemetry.tankLevelPct!.toStringAsFixed(0)}%) — consider refilling'));
    }

    if (messages.isEmpty) return const SizedBox.shrink();

    final bgColor     = AppColors.critical.withValues(alpha: isDark ? 0.12 : 0.08);
    final borderColor = AppColors.critical.withValues(alpha: isDark ? 0.4  : 0.25);
    final textColor   = isDark ? const Color(0xFFFCA5A5) : AppColors.critical;
    final iconColor   = AppColors.critical;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: messages
            .map(
              (a) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(a.icon, color: iconColor, size: 17),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(a.message,
                          style: TextStyle(fontSize: 13, color: textColor, height: 1.4)),
                    ),
                  ],
                ),
              ),
            )
            .toList(),
      ),
    );
  }
}

class _Alert {
  final IconData icon;
  final String message;
  _Alert(this.icon, this.message);
}
