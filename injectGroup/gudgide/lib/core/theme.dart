import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Intentional warm earth + deep forest palette — not purple-on-white AI defaults.
class GudGuideTheme {
  static const forest = Color(0xFF1B3A2F);
  static const clay = Color(0xFFC45C26);
  static const sand = Color(0xFFF3EDE3);
  static const ink = Color(0xFF14201A);
  static const mist = Color(0xFFE7E0D4);

  static ThemeData light() {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.light(
        primary: forest,
        onPrimary: sand,
        secondary: clay,
        onSecondary: Colors.white,
        surface: sand,
        onSurface: ink,
        outline: mist,
      ),
      scaffoldBackgroundColor: sand,
    );
    return base.copyWith(
      textTheme: GoogleFonts.sourceSerif4TextTheme(base.textTheme).apply(
        bodyColor: ink,
        displayColor: ink,
      ).copyWith(
        headlineLarge: GoogleFonts.fraunces(
          fontSize: 32,
          fontWeight: FontWeight.w600,
          height: 1.15,
          color: ink,
        ),
        titleLarge: GoogleFonts.fraunces(
          fontSize: 22,
          fontWeight: FontWeight.w600,
          height: 1.2,
          color: ink,
        ),
        bodyMedium: GoogleFonts.sourceSans3(
          fontSize: 15,
          height: 1.35,
          color: ink,
        ),
        labelLarge: GoogleFonts.sourceSans3(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: sand,
        foregroundColor: ink,
        elevation: 0,
        titleTextStyle: GoogleFonts.fraunces(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: ink,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: mist,
        indicatorColor: forest.withValues(alpha: 0.12),
        labelTextStyle: WidgetStatePropertyAll(
          GoogleFonts.sourceSans3(fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: forest,
          foregroundColor: sand,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: mist),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      ),
    );
  }
}
