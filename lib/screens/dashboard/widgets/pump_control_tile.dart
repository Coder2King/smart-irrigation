import 'package:flutter/material.dart';

class PumpControlTile extends StatelessWidget {
  final int pumpNumber;
  final bool currentState;
  final bool isManual;
  final ValueChanged<bool> onToggle;

  const PumpControlTile({
    super.key,
    required this.pumpNumber,
    required this.currentState,
    required this.isManual,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF2A2A2A), width: 0.5),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pump $pumpNumber',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  isManual ? 'Zone $pumpNumber · manual override' : 'Zone $pumpNumber · auto mode',
                  style: const TextStyle(fontSize: 11, color: Color(0xFF9CA3AF)),
                ),
              ],
            ),
          ),
          // Disable toggle in auto mode — visual lock
          Opacity(
            opacity: isManual ? 1.0 : 0.35,
            child: Switch(
              value: currentState,
              onChanged: isManual ? onToggle : null,
              activeThumbColor: const Color(0xFF6EE7B7),
              activeTrackColor: const Color(0xFF059669),
              inactiveThumbColor: const Color(0xFF9CA3AF),
              inactiveTrackColor: const Color(0xFF374151),
            ),
          ),
        ],
      ),
    );
  }
}