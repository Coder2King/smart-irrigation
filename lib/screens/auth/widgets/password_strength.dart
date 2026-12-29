import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_irrigation/providers/theme_provider.dart';
import 'package:smart_irrigation/theme/app_theme.dart';

enum _Strength { empty, weak, fair, strong }

_Strength _evaluate(String password) {
  if (password.isEmpty) return _Strength.empty;
  int score = 0;
  if (password.length >= 8)                              score++;
  if (RegExp(r'[A-Z]').hasMatch(password))               score++;
  if (RegExp(r'[0-9]').hasMatch(password))               score++;
  if (RegExp(r'[!@#\$&*~%^()_\-+=]').hasMatch(password)) score++;
  if (score <= 1) return _Strength.weak;
  if (score == 2 || score == 3) return _Strength.fair;
  return _Strength.strong;
}

class PasswordStrengthBar extends ConsumerWidget {
  final String password;
  const PasswordStrengthBar({super.key, required this.password});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark    = ref.watch(isDarkModeProvider);
    final strength  = _evaluate(password);
    final trackColor= isDark ? DarkColors.border : LightColors.border;

    if (strength == _Strength.empty) return const SizedBox.shrink();

    final Color fillColor;
    final String label;
    final int filledBars;

    switch (strength) {
      case _Strength.weak:
        fillColor  = isDark ? DarkColors.danger  : LightColors.danger;
        label      = 'Weak password';
        filledBars = 1;
      case _Strength.fair:
       fillColor = AppColors.warning;
        label      = 'Fair password';
        filledBars = 2;
      case _Strength.strong:
        fillColor  = isDark ? DarkColors.success : LightColors.success;
        label      = 'Strong password';
        filledBars = 3;
      case _Strength.empty:
        return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        Row(
          children: List.generate(3, (i) {
            return Expanded(
              child: Container(
                margin: EdgeInsets.only(right: i < 2 ? 4 : 0),
                height: 3,
                decoration: BoxDecoration(
                  color: i < filledBars ? fillColor : trackColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 5),
        Text(
          label,
          style: TextStyle(fontSize: 11, color: fillColor),
        ),
      ],
    );
  }
}