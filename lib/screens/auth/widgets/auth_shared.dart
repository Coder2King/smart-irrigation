
import 'package:flutter/material.dart';

// ── Logo badge ────────────────────────────────────────────────────────────────
class LogoBadge extends StatelessWidget {
  final bool isDark;
  final Color cardBg;
  final Color border;
  final Color hi;

  const LogoBadge({
    super.key,
    required this.isDark,
    required this.cardBg,
    required this.border,
    required this.hi,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border, width: 0.5),
      ),
      child: Icon(Icons.local_florist_outlined, color: hi, size: 30),
    );
  }
}

// ── Primary auth button ───────────────────────────────────────────────────────
class AuthButton extends StatelessWidget {
  final String label;
  final bool isLoading;
  final Color highlight;
  final bool isDark;
  final VoidCallback onPressed;

  const AuthButton({
    super.key,
    required this.label,
    required this.isLoading,
    required this.highlight,
    required this.isDark,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: ElevatedButton(
        onPressed: isLoading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: highlight,
          foregroundColor: isDark ? Colors.black : Colors.white,
          disabledBackgroundColor: highlight.withValues(alpha:0.5),
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        child: isLoading
            ? SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: isDark ? Colors.black : Colors.white,
                ),
              )
            : Text(label,
                style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w500)),
      ),
    );
  }
}

// ── Error banner ──────────────────────────────────────────────────────────────
class ErrorBanner extends StatelessWidget {
  final String message;
  final Color color;

  const ErrorBanner({super.key, required this.message, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.4), width: 0.5),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded, color: color, size: 16),
          const SizedBox(width: 10),
          Expanded(
            child: Text(message,
              style: TextStyle(fontSize: 13, color: color, height: 1.4)),
          ),
        ],
      ),
    );
  }
}