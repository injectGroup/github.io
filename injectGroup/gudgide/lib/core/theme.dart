import 'package:flutter/material.dart';
import 'package:gudgide/core/typography.dart';

/// Centralized GudGuide brand color tokens.
///
/// Why: keep the approved warm gold / cream / earth palette in one place.
/// Screens should use [ThemeData] / [ColorScheme] (and these named tokens when
/// a scheme role is too coarse).
abstract final class GudGuideColors {
  // Core light palette
  static const primary = Color(0xFF7B5800);
  static const secondary = Color(0xFF6C5C3F);
  static const tertiary = Color(0xFF4C6545);
  static const alternate = Color(0xFF969088);
  static const primaryText = Color(0xFF000000);
  static const cream = Color(0xFFF7F0E7);
  static const primaryBackground = Color(0xFFFFFFFF);
  static const secondaryBackground = Color(0xFF1E1B16);
  static const accentSoft = Color(0xFFF6F3EF);
  static const accentGoldWash = Color(0x3E755B00);
  static const accentMuted = Color(0x5D807667);
  static const accentCream = Color(0xFFF6E0BB);
  static const success = Color(0xFF486549);
  static const warning = Color(0xFFFCBF49);
  static const error = Color(0xFFBA1A1A);
  static const info = Color(0xFF003049);
  static const line = Color(0xFF807667);
  static const goldBright = Color(0xFFB48307);

  // Dark surfaces reuse secondaryBackground + cream text for contrast.
  static const darkSurface = Color(0xFF2A261F);
  static const darkSurfaceHigh = Color(0xFF353028);
  static const darkOutline = Color(0xFF9A9184);
}

/// App-wide light / dark Material 3 themes + typed helpers.
abstract final class GudGuideTheme {
  /// Bot fill — tertiary green in light, bright gold on dark for contrast.
  static Color botFill(Brightness brightness) => brightness == Brightness.dark
      ? GudGuideColors.goldBright
      : GudGuideColors.tertiary;

  static Color botEye(Brightness brightness) => brightness == Brightness.dark
      ? GudGuideColors.secondaryBackground
      : GudGuideColors.cream;

  static Color botPupil(Brightness brightness) => brightness == Brightness.dark
      ? GudGuideColors.cream
      : GudGuideColors.primaryText;

  static ThemeData light() => _build(
        brightness: Brightness.light,
        scheme: const ColorScheme.light(
          primary: GudGuideColors.primary,
          onPrimary: GudGuideColors.cream,
          primaryContainer: GudGuideColors.accentCream,
          onPrimaryContainer: GudGuideColors.primaryText,
          secondary: GudGuideColors.secondary,
          onSecondary: GudGuideColors.cream,
          tertiary: GudGuideColors.tertiary,
          onTertiary: GudGuideColors.cream,
          surface: GudGuideColors.primaryBackground,
          onSurface: GudGuideColors.primaryText,
          surfaceContainerHighest: GudGuideColors.accentSoft,
          onSurfaceVariant: GudGuideColors.secondary,
          outline: GudGuideColors.line,
          outlineVariant: GudGuideColors.alternate,
          error: GudGuideColors.error,
          onError: GudGuideColors.cream,
        ),
        scaffold: GudGuideColors.accentSoft,
        appBarBg: GudGuideColors.accentSoft,
        navBg: GudGuideColors.cream,
        inputFill: GudGuideColors.primaryBackground,
        bubbleAi: GudGuideColors.primaryBackground,
        bubbleUser: GudGuideColors.accentCream,
      );

  static ThemeData dark() => _build(
        brightness: Brightness.dark,
        scheme: const ColorScheme.dark(
          primary: GudGuideColors.goldBright,
          onPrimary: GudGuideColors.secondaryBackground,
          primaryContainer: GudGuideColors.primary,
          onPrimaryContainer: GudGuideColors.cream,
          secondary: GudGuideColors.alternate,
          onSecondary: GudGuideColors.secondaryBackground,
          tertiary: GudGuideColors.tertiary,
          onTertiary: GudGuideColors.cream,
          surface: GudGuideColors.secondaryBackground,
          onSurface: GudGuideColors.cream,
          surfaceContainerHighest: GudGuideColors.darkSurface,
          onSurfaceVariant: GudGuideColors.accentCream,
          outline: GudGuideColors.darkOutline,
          outlineVariant: GudGuideColors.line,
          error: GudGuideColors.error,
          onError: GudGuideColors.cream,
        ),
        scaffold: GudGuideColors.secondaryBackground,
        appBarBg: GudGuideColors.secondaryBackground,
        navBg: GudGuideColors.darkSurface,
        inputFill: GudGuideColors.darkSurface,
        bubbleAi: GudGuideColors.darkSurface,
        bubbleUser: GudGuideColors.primary,
      );

  static ThemeData _build({
    required Brightness brightness,
    required ColorScheme scheme,
    required Color scaffold,
    required Color appBarBg,
    required Color navBg,
    required Color inputFill,
    required Color bubbleAi,
    required Color bubbleUser,
  }) {
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffold,
    );

    // Why: Outfit (display) + Inter/SF Pro/Roboto (body) + Roboto/SF (label)
    // keep hierarchy while matching iOS / Android / web native-adjacent faces.
    final body = GudGuideTypography.applyBodyTheme(
      base.textTheme,
      bodyColor: scheme.onSurface,
    );

    return base.copyWith(
      textTheme: body.copyWith(
        headlineLarge: GudGuideTypography.display(
          fontSize: 32,
          fontWeight: FontWeight.w600,
          height: 1.15,
          color: scheme.onSurface,
        ),
        headlineMedium: GudGuideTypography.display(
          fontSize: 28,
          fontWeight: FontWeight.w600,
          height: 1.2,
          color: scheme.onSurface,
        ),
        titleLarge: GudGuideTypography.display(
          fontSize: 22,
          fontWeight: FontWeight.w600,
          height: 1.2,
          color: scheme.onSurface,
        ),
        titleMedium: GudGuideTypography.body(
          fontSize: 16,
          fontWeight: FontWeight.w500,
          color: scheme.onSurface,
        ),
        bodyLarge: GudGuideTypography.body(
          fontSize: 16,
          height: 1.4,
          color: scheme.onSurface,
        ),
        bodyMedium: GudGuideTypography.body(
          fontSize: 15,
          height: 1.4,
          color: scheme.onSurface,
        ),
        bodySmall: GudGuideTypography.body(
          fontSize: 13,
          height: 1.35,
          color: scheme.onSurfaceVariant,
        ),
        labelLarge: GudGuideTypography.label(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
          color: scheme.onSurface,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: appBarBg,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: GudGuideTypography.display(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: scheme.onSurface,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: navBg,
        indicatorColor: scheme.primary.withValues(alpha: 0.16),
        labelTextStyle: WidgetStatePropertyAll(
          GudGuideTypography.label(fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.onSurface,
          side: BorderSide(color: scheme.outline),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: inputFill,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: scheme.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: scheme.outline.withValues(alpha: 0.5)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      ),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainerHighest,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dividerTheme: DividerThemeData(color: scheme.outline.withValues(alpha: 0.35)),
      extensions: <ThemeExtension<dynamic>>[
        GudGuideChatColors(aiBubble: bubbleAi, userBubble: bubbleUser),
      ],
    );
  }
}

/// Chat bubble colors that differ from generic surface roles.
@immutable
class GudGuideChatColors extends ThemeExtension<GudGuideChatColors> {
  const GudGuideChatColors({
    required this.aiBubble,
    required this.userBubble,
  });

  final Color aiBubble;
  final Color userBubble;

  static GudGuideChatColors of(BuildContext context) {
    return Theme.of(context).extension<GudGuideChatColors>() ??
        GudGuideChatColors(
          aiBubble: Theme.of(context).colorScheme.surface,
          userBubble: Theme.of(context).colorScheme.primaryContainer,
        );
  }

  @override
  GudGuideChatColors copyWith({Color? aiBubble, Color? userBubble}) {
    return GudGuideChatColors(
      aiBubble: aiBubble ?? this.aiBubble,
      userBubble: userBubble ?? this.userBubble,
    );
  }

  @override
  GudGuideChatColors lerp(ThemeExtension<GudGuideChatColors>? other, double t) {
    if (other is! GudGuideChatColors) return this;
    return GudGuideChatColors(
      aiBubble: Color.lerp(aiBubble, other.aiBubble, t)!,
      userBubble: Color.lerp(userBubble, other.userBubble, t)!,
    );
  }
}
