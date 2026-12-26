import 'package:flutter/material.dart';

class AppTheme {
  // ── Colour palette ────────────────────────────────────────────────────────
  static const Color primary     = Color(0xFF5C6BC0); // Indigo
  static const Color primaryDark = Color(0xFF3949AB);
  static const Color accent      = Color(0xFF64FFDA); // Teal accent
  static const Color accentWarm  = Color(0xFFFFB74D); // Amber
  static const Color background  = Color(0xFF0F0F1A); // Deep navy
  static const Color surface     = Color(0xFF1A1A2E); // Navy card
  static const Color surfaceVariant = Color(0xFF16213E);
  static const Color onBackground   = Color(0xFFFFFFFF);
  static const Color onSurface      = Color(0xFFE0E0E0);
  static const Color success  = Color(0xFF66BB6A);
  static const Color warning  = Color(0xFFFFB74D);
  static const Color error    = Color(0xFFEF5350);
  static const Color listening = Color(0xFF26C6DA);

  // Feature card gradient pairs [start, end]
  static const List<List<Color>> cardGradients = [
    [Color(0xFF5C6BC0), Color(0xFF3F51B5)], // Indigo - describe
    [Color(0xFF26A69A), Color(0xFF00695C)], // Teal   - read text
    [Color(0xFFEF6C00), Color(0xFFE65100)], // Orange - currency
    [Color(0xFF7B1FA2), Color(0xFF4A148C)], // Purple - obstacles
    [Color(0xFF1565C0), Color(0xFF0D47A1)], // Blue   - enroll
    [Color(0xFF37474F), Color(0xFF263238)], // Grey   - recognize
    [Color(0xFF2E7D32), Color(0xFF1B5E20)], // Green  - belongings
    [Color(0xFFAD1457), Color(0xFF880E4F)], // Pink   - ask
    [Color(0xFF00695C), Color(0xFF004D40)], // Dark teal - help
  ];

  static ThemeData get darkTheme {
    return ThemeData(
      brightness: Brightness.dark,
      colorScheme: const ColorScheme.dark(
        primary: primary,
        secondary: accent,
        surface: surface,
        error: error,
        onPrimary: Colors.white,
        onSecondary: Colors.black,
        onSurface: onSurface,
      ),
      scaffoldBackgroundColor: background,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: Colors.white,
          letterSpacing: 0.5,
        ),
        iconTheme: const IconThemeData(color: Colors.white),
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardTheme(
        color: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20)),
        margin: const EdgeInsets.symmetric(horizontal: 0, vertical: 0),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(double.infinity, 56),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14)),
          textStyle:
              const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          elevation: 0,
        ),
      ),
      iconTheme: const IconThemeData(color: accent, size: 28),
      textTheme: const TextTheme(
        displayLarge: TextStyle(
            fontSize: 30, fontWeight: FontWeight.w800, color: onBackground),
        displayMedium: TextStyle(
            fontSize: 24, fontWeight: FontWeight.w700, color: onBackground),
        headlineLarge: TextStyle(
            fontSize: 20, fontWeight: FontWeight.w700, color: onBackground),
        headlineMedium: TextStyle(
            fontSize: 17, fontWeight: FontWeight.w600, color: onSurface),
        bodyLarge: TextStyle(
            fontSize: 16, color: onSurface, height: 1.5),
        bodyMedium: TextStyle(
            fontSize: 14, color: onSurface, height: 1.4),
        labelLarge: TextStyle(
            fontSize: 14, fontWeight: FontWeight.w700, color: accent,
            letterSpacing: 0.8),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceVariant,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.white12),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: accent, width: 1.5),
        ),
        labelStyle: const TextStyle(color: Colors.white54),
        hintStyle: const TextStyle(color: Colors.white38),
      ),
      sliderTheme: const SliderThemeData(
        activeTrackColor: primary,
        inactiveTrackColor: surfaceVariant,
        thumbColor: accent,
        overlayColor: Color(0x295C6BC0),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? accent : Colors.grey),
        trackColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected)
                ? accent.withOpacity(0.4)
                : Colors.white12),
      ),
      useMaterial3: true,
    );
  }
}
