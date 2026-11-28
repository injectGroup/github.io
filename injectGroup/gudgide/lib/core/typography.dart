import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

/// gudgide type roles: several sans families + platform-similar fallbacks.
///
/// | Role    | Brand face (all platforms) | Similar native fallbacks                          |
/// | ------- | -------------------------- | ------------------------------------------------- |
/// | display | Outfit                     | SF Pro Display · Roboto · Segoe UI                |
/// | body    | Inter                      | SF Pro Text · Roboto · Segoe UI · system-ui       |
/// | label   | Roboto                     | SF Pro Text · Noto Sans · Segoe UI                |
///
/// Why: keep clear hierarchy (three families) while iOS / Android / web each
/// resolve to a familiar local face when Google Fonts are slow or offline.
abstract final class GudGideTypography {
  static const displayGoogleName = 'Outfit';
  static const bodyGoogleName = 'Inter';
  static const labelGoogleName = 'Roboto';

  /// Primary brand family for [role] (same on iOS, Android, and web).
  static String primaryFamily(GudGideTypeRole role) => switch (role) {
        GudGideTypeRole.display => displayGoogleName,
        GudGideTypeRole.body => bodyGoogleName,
        GudGideTypeRole.label => labelGoogleName,
      };

  /// Platform-similar faces after the brand family.
  static List<String> fallbacksFor(GudGideTypeRole role) {
    final otherBrand = switch (role) {
      GudGideTypeRole.display => <String>[bodyGoogleName, labelGoogleName],
      GudGideTypeRole.body => <String>[labelGoogleName, displayGoogleName],
      GudGideTypeRole.label => <String>[bodyGoogleName, displayGoogleName],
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
        fontFamilyFallback: fallbacksFor(GudGideTypeRole.display),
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
        fontFamilyFallback: fallbacksFor(GudGideTypeRole.body),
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
        fontFamilyFallback: fallbacksFor(GudGideTypeRole.label),
      );

  /// Apply Inter to every role on [base] without `GoogleFonts.interTextTheme`.
  ///
  /// Why: `google_fonts` still types TextTheme from `package:flutter/material.dart`,
  /// while this app uses `material_ui` TextTheme — those are incompatible types.
  /// `GoogleFonts.inter(textStyle:)` only needs shared [TextStyle], so we rebuild
  /// a material_ui [TextTheme] role-by-role (same mapping as interTextTheme).
  static TextTheme applyBodyTheme(TextTheme base, {required Color bodyColor}) {
    final bodyFallbacks = fallbacksFor(GudGideTypeRole.body);
    TextStyle interRole(TextStyle? style) => GoogleFonts.inter(textStyle: style)
        .copyWith(fontFamilyFallback: bodyFallbacks);

    return TextTheme(
      displayLarge: interRole(base.displayLarge),
      displayMedium: interRole(base.displayMedium),
      displaySmall: interRole(base.displaySmall),
      headlineLarge: interRole(base.headlineLarge),
      headlineMedium: interRole(base.headlineMedium),
      headlineSmall: interRole(base.headlineSmall),
      titleLarge: interRole(base.titleLarge),
      titleMedium: interRole(base.titleMedium),
      titleSmall: interRole(base.titleSmall),
      bodyLarge: interRole(base.bodyLarge),
      bodyMedium: interRole(base.bodyMedium),
      bodySmall: interRole(base.bodySmall),
      labelLarge: interRole(base.labelLarge),
      labelMedium: interRole(base.labelMedium),
      labelSmall: interRole(base.labelSmall),
    ).apply(
      bodyColor: bodyColor,
      displayColor: bodyColor,
    );
  }

  /// Native faces that look similar to the brand family on this platform.
  static List<String> _similarNativeFallbacks(GudGideTypeRole role) {
    if (kIsWeb) {
      return switch (role) {
        GudGideTypeRole.display => const <String>[
            'system-ui',
            '-apple-system',
            'BlinkMacSystemFont',
            'Segoe UI',
            'Roboto',
          ],
        GudGideTypeRole.body => const <String>[
            'system-ui',
            '-apple-system',
            'BlinkMacSystemFont',
            'Segoe UI',
            'Roboto',
          ],
        GudGideTypeRole.label => const <String>[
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
          GudGideTypeRole.display => const <String>[
              '.SF Pro Display',
              '.SF Pro Text',
              'Helvetica Neue',
            ],
          GudGideTypeRole.body || GudGideTypeRole.label => const <String>[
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

enum GudGideTypeRole { display, body, label }
