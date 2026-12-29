import 'package:flutter/material.dart';

class FlowCard extends StatelessWidget {
  final String pumpLabel;
  final double flowLpm;
  final bool pumpOn;
  final bool isDryWell;
  final bool isLeak;

  const FlowCard({
    super.key,
    required this.pumpLabel,
    required this.flowLpm,
    required this.pumpOn,
    this.isDryWell = false,
    this.isLeak = false,
  });

  @override
  Widget build(BuildContext context) {
    final hasWarning = isDryWell || isLeak;
    final flowColor = hasWarning
        ? const Color(0xFFF87171)
        : const Color(0xFF6EE7B7);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: hasWarning ? const Color(0xFF7F1D1D) : const Color(0xFF2A2A2A),
          width: 0.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(pumpLabel,
                style: const TextStyle(fontSize: 12, color: Color(0xFF9CA3AF))),
              _PumpBadge(isOn: pumpOn),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            flowLpm.toStringAsFixed(1),
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w500,
              color: flowColor,
            ),
          ),
          const Text('L / min',
            style: TextStyle(fontSize: 11, color: Color(0xFF6B7280))),
          if (isDryWell) ...[
            const SizedBox(height: 6),
            const Row(children: [
              Icon(Icons.warning_amber_rounded, color: Color(0xFFF87171), size: 13),
              SizedBox(width: 4),
              Text('No flow detected',
                style: TextStyle(fontSize: 11, color: Color(0xFFF87171))),
            ]),
          ],
          if (isLeak) ...[
            const SizedBox(height: 6),
            const Row(children: [
              Icon(Icons.water_drop, color: Color(0xFFF87171), size: 13),
              SizedBox(width: 4),
              Text('Leak suspected',
                style: TextStyle(fontSize: 11, color: Color(0xFFF87171))),
            ]),
          ],
        ],
      ),
    );
  }
}

class _PumpBadge extends StatelessWidget {
  final bool isOn;
  const _PumpBadge({required this.isOn});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: isOn ? const Color(0xFF14532D) : const Color(0xFF1F2937),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        isOn ? 'ON' : 'OFF',
        style: TextStyle(
          fontSize: 10,
          color: isOn ? const Color(0xFF6EE7B7) : const Color(0xFF6B7280),
        ),
      ),
    );
  }
}