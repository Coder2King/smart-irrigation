import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_irrigation/providers/theme_provider.dart';
import 'package:smart_irrigation/theme/app_theme.dart';

class AuthTextField extends ConsumerStatefulWidget {
  final String label;
  final String hint;
  final IconData prefixIcon;
  final bool isPassword;
  final TextEditingController controller;
  final TextInputType keyboardType;
  final String? Function(String?)? validator;
  final void Function(String)? onChanged;

  const AuthTextField({
    super.key,
    required this.label,
    required this.hint,
    required this.prefixIcon,
    required this.controller,
    this.isPassword = false,
    this.keyboardType = TextInputType.text,
    this.validator,
    this.onChanged,
  });

  @override
  ConsumerState<AuthTextField> createState() => _AuthTextFieldState();
}

class _AuthTextFieldState extends ConsumerState<AuthTextField> {
  bool _obscure = true;
  

  @override
  Widget build(BuildContext context) {
    final isDark    = ref.watch(isDarkModeProvider);
    final fieldBg   = isDark ? DarkColors.surfaceElevated : LightColors.surfaceElevated;
    final border    = isDark ? DarkColors.border          : LightColors.border;
    final hi        = isDark ? DarkColors.highlight    : LightColors.highlight;
    final textPri   = isDark ? DarkColors.textPrimary  : LightColors.textPrimary;
    final textMuted = isDark ? DarkColors.textMuted    : LightColors.textMuted;
    final labelColor= isDark ? DarkColors.sectionLabel : LightColors.sectionLabel;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Field label
        Text(
          widget.label.toUpperCase(),
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: labelColor,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 6),

        // Input field
        Focus(
          onFocusChange: (focused) => setState(() => _obscure = widget.isPassword && focused ? true : _obscure),
          child: TextFormField(
            controller: widget.controller,
            obscureText: widget.isPassword && _obscure,
            keyboardType: widget.keyboardType,
            validator: widget.validator,
            onChanged: widget.onChanged,
            style: TextStyle(color: textPri, fontSize: 14),
            decoration: InputDecoration(
              hintText: widget.hint,
              hintStyle: TextStyle(color: textMuted.withValues(alpha:0.5), fontSize: 14),
              filled: true,
              fillColor: fieldBg,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              prefixIcon: Icon(widget.prefixIcon, color: textMuted, size: 18),
              suffixIcon: widget.isPassword
                  ? IconButton(
                      icon: Icon(
                        _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                        color: textMuted,
                        size: 18,
                      ),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    )
                  : null,
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: border, width: 0.5),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: hi, width: 1.0),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                  color: isDark ? DarkColors.danger : LightColors.danger,
                  width: 0.5,
                ),
              ),
              focusedErrorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                  color: isDark ? DarkColors.danger : LightColors.danger,
                  width: 1.0,
                ),
              ),
              errorStyle: TextStyle(
                color: isDark ? DarkColors.danger : LightColors.danger,
                fontSize: 11,
              ),
            ),
          ),
        ),
      ],
    );
  }
}