import 'package:flutter/material.dart';

// ── Global accent palette ─────────────────────────────────────────────────────
class AppColors {
  static const cyan     = Color(0xFF00BCD4); // Primary cyan/teal glow
  static const water    = Color(0xFF29B6F6); // Light sky blue
  static const sun      = Color(0xFFFFB300); // Amber
  static const warning  = Color(0xFFFF8F00); // Orange warning
  static const critical = Color(0xFFEF5350); // Red
  // Aliases kept for existing code
  static const emerald  = cyan;
}

// ── LIGHT: "Clear Water AgriTech" ────────────────────────────────────────────
// Cool blue-gray canvas, near-white cards, deep teal accents.
// Mood: precise water-management dashboard on a bright morning.
class LightColors {
  static const background      = Color(0xFFEEF4F7); // Cool blue-gray canvas
  static const surface         = Color(0xFFFAFCFD); // Near-white card
  static const surfaceElevated = Color(0xFFE0EBF1); // Elevated section
  static const highlight       = Color(0xFF00695C); // Deep teal
  static const highlightDim    = Color(0xFFB2DFDB); // Soft teal
  static const textPrimary     = Color(0xFF0D2137); // Deep ocean text
  static const textMuted       = Color(0xFF4A7289); // Muted ocean blue
  static const border          = Color(0xFFCFE2EB); // Cool border

  static const card         = surface;
  static const cardBorder   = border;
  static const danger       = AppColors.critical;
  static const success      = highlight;
  static const sectionLabel = textMuted;
}

// ── DARK: "Ocean Control Room" ────────────────────────────────────────────────
// Deep ocean black backgrounds, cyan glow accents, OLED-tuned.
// Mood: submarine command center monitoring irrigation overnight.
class DarkColors {
  static const background      = Color(0xFF04111A); // Deep ocean black
  static const surface         = Color(0xFF071E2C); // Dark navy panel
  static const surfaceElevated = Color(0xFF0C2A3C); // Elevated section
  static const highlight       = Color(0xFF00BCD4); // Cyan glow
  static const highlightDim    = Color(0xFF003D47); // Deep dim teal
  static const textPrimary     = Color(0xFFE0F4FA); // Cool ice white
  static const textMuted       = Color(0xFF6EA8BE); // Muted ocean blue
  static const border          = Color(0xFF0D3347); // Dark ocean border

  static const card         = surface;
  static const cardBorder   = border;
  static const danger       = AppColors.critical;
  static const success      = highlight;
  static const sectionLabel = textMuted;
}

// ── Theme builder ─────────────────────────────────────────────────────────────
class AppTheme {
  static ThemeData get lightTheme => _build(isDark: false);
  static ThemeData get darkTheme  => _build(isDark: true);

  static ThemeData _build({required bool isDark}) {
    final bg      = isDark ? DarkColors.background      : LightColors.background;
    final surface = isDark ? DarkColors.surface          : LightColors.surface;
    final elevated = isDark ? DarkColors.surfaceElevated : LightColors.surfaceElevated;
    final text    = isDark ? DarkColors.textPrimary      : LightColors.textPrimary;
    final hi      = isDark ? DarkColors.highlight        : LightColors.highlight;
    final border  = isDark ? DarkColors.border           : LightColors.border;

    return ThemeData(
      brightness:              isDark ? Brightness.dark : Brightness.light,
      scaffoldBackgroundColor: bg,
      primaryColor:            hi,
      fontFamily:              'Inter',
      colorScheme: ColorScheme(
        brightness:  isDark ? Brightness.dark : Brightness.light,
        primary:     hi,
        onPrimary:   Colors.white,
        secondary:   AppColors.water,
        onSecondary: Colors.white,
        error:       AppColors.critical,
        onError:     Colors.white,
        surface:     surface,
        onSurface:   text,
      ),
      cardTheme: CardThemeData(
        color:       surface,
        elevation:   isDark ? 0 : 2,
        shadowColor: Colors.black.withValues(alpha: 0.06),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: isDark ? BorderSide(color: border, width: 1) : BorderSide.none,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled:         true,
        fillColor:      elevated,
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: border, width: 1)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: hi, width: 1.5)),
        errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppColors.critical, width: 1)),
        focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppColors.critical, width: 1.5)),
        hintStyle:  TextStyle(color: isDark ? DarkColors.textMuted : LightColors.textMuted, fontSize: 14),
        labelStyle: TextStyle(color: isDark ? DarkColors.textMuted : LightColors.textMuted, fontSize: 14),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor:         hi,
          foregroundColor:         Colors.white,
          disabledBackgroundColor: hi.withValues(alpha: 0.4),
          elevation:  0,
          padding:    const EdgeInsets.symmetric(vertical: 16, horizontal: 28),
          shape:      RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle:  const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: 0.2),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: hi),
      ),
      dividerColor: border,
      dividerTheme: DividerThemeData(color: border, thickness: 1),
      switchTheme: SwitchThemeData(
        thumbColor:  WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? hi : null),
        trackColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? hi.withValues(alpha: 0.4) : null),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
