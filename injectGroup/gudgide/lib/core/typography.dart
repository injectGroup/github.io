import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// GudGuide type roles: several sans families + platform-similar fallbacks.
///
/// | Role    | Brand face (all platforms) | Similar native fallbacks                          |
/// | ------- | -------------------------- | ------------------------------------------------- |
/// | display | Outfit                     | SF Pro Display · Roboto · Segoe UI                |
/// | body    | Inter                      | SF Pro Text · Roboto · Segoe UI · system-ui       |
/// | label   | Roboto                     | SF Pro Text · Noto Sans · Segoe UI                |
///
/// Why: keep clear hierarchy (three families) while iOS / Android / web each
/// resolve to a familiar local face when Google Fonts are slow or offline.
abstract final class GudGuideTypography {
  static const displayGoogleName = 'Outfit';
  static const bodyGoogleName = 'Inter';
  static const labelGoogleName = 'Roboto';

  /// Primary brand family for [role] (same on iOS, Android, and web).
  static String primaryFamily(GudGuideTypeRole role) => switch (role) {
        GudGuideTypeRole.display => displayGoogleName,
        GudGuideTypeRole.body => bodyGoogleName,
        GudGuideTypeRole.label => labelGoogleName,
      };

  /// Platform-similar faces after the brand family.
  static List<String> fallbacksFor(GudGuideTypeRole role) {
    final otherBrand = switch (role) {
      GudGuideTypeRole.display => <String>[bodyGoogleName, labelGoogleName],
      GudGuideTypeRole.body => <String>[labelGoogleName, displayGoogleName],
      GudGuideTypeRole.label => <String>[bodyGoogleName, displayGoogleName],
    };

    return <String>[
      ..._similarNativeFallbacks(role),
      ...otherBrand,
      'Helvetica Neue',
      'Helvetica',
      'Arial',
      'sans-serif',
    ];
  }

  /// CSS `font-family` for the Flutter web shell (loading / no-JS).
  static String get webCssFontStack =>
      '"$bodyGoogleName", "$labelGoogleName", "$displayGoogleName", '
      'system-ui, -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, '
      '"Helvetica Neue", Arial, sans-serif';

  static TextStyle display({
    double? fontSize,
    FontWeight? fontWeight,
    double? height,
    double? letterSpacing,
    Color? color,
  }) =>
      GoogleFonts.outfit(
        fontSize: fontSize,
        fontWeight: fontWeight,
        height: height,
        letterSpacing: letterSpacing,
        color: color,
      ).copyWith(
        fontFamilyFallback: fallbacksFor(GudGuideTypeRole.display),
      );

  static TextStyle body({
    double? fontSize,
    FontWeight? fontWeight,
    double? height,
    double? letterSpacing,
    Color? color,
  }) =>
      GoogleFonts.inter(
        fontSize: fontSize,
        fontWeight: fontWeight,
        height: height,
        letterSpacing: letterSpacing,
        color: color,
      ).copyWith(
        fontFamilyFallback: fallbacksFor(GudGuideTypeRole.body),
      );

  static TextStyle label({
    double? fontSize,
    FontWeight? fontWeight,
    double? height,
    double? letterSpacing,
    Color? color,
  }) =>
      GoogleFonts.roboto(
        fontSize: fontSize,
        fontWeight: fontWeight,
        height: height,
        letterSpacing: letterSpacing,
        color: color,
      ).copyWith(
        fontFamilyFallback: fallbacksFor(GudGuideTypeRole.label),
      );

  static TextTheme applyBodyTheme(TextTheme base, {required Color bodyColor}) {
    return GoogleFonts.interTextTheme(base).apply(
      bodyColor: bodyColor,
      displayColor: bodyColor,
    );
  }

  /// Native faces that look similar to the brand family on this platform.
  static List<String> _similarNativeFallbacks(GudGuideTypeRole role) {
    if (kIsWeb) {
      return switch (role) {
        GudGuideTypeRole.display => const <String>[
            'system-ui',
            '-apple-system',
            'BlinkMacSystemFont',
            'Segoe UI',
            'Roboto',
          ],
        GudGuideTypeRole.body => const <String>[
            'system-ui',
            '-apple-system',
            'BlinkMacSystemFont',
            'Segoe UI',
            'Roboto',
          ],
        GudGuideTypeRole.label => const <String>[
            'system-ui',
            'Segoe UI',
            'Roboto',
            '-apple-system',
          ],
      };
    }

    switch (defaultTargetPlatform) {
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
        // SF Pro ≈ Inter/Outfit (geometric neo-grotesque); Helvetica as last Apple stop.
        return switch (role) {
          GudGuideTypeRole.display => const <String>[
              '.SF Pro Display',
              '.SF Pro Text',
              'Helvetica Neue',
            ],
          GudGuideTypeRole.body || GudGuideTypeRole.label => const <String>[
              '.SF Pro Text',
              '.SF UI Text',
              'Helvetica Neue',
            ],
        };
      case TargetPlatform.android:
      case TargetPlatform.fuchsia:
        // Roboto / Noto are the Material-native pair closest to Inter/Outfit.
        return const <String>['Roboto', 'Noto Sans'];
      case TargetPlatform.windows:
        return const <String>['Segoe UI', 'Arial'];
      case TargetPlatform.linux:
        return const <String>['Roboto', 'Ubuntu', 'Cantarell', 'Noto Sans'];
    }
  }
}

enum GudGuideTypeRole { display, body, label }
