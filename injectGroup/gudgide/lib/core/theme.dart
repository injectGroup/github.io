import 'package:flutter/material.dart';
import 'package:gudgide/core/typography.dart';

/// Centralized gudgide brand color tokens.
///
/// Why: keep the approved warm gold / cream / earth palette in one place.
/// Screens should use [ThemeData] / [ColorScheme] (and these named tokens when
/// a scheme role is too coarse).
abstract final class GudGideColors {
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
  /// Deep navy info / travel-agency blue (hue ~200°, fits the earth palette).
  static const info = Color(0xFF003049);
  /// Lighter agency blue for dark surfaces — same hue as [info], eased saturation.
  static const infoBright = Color(0xFF3F83A6);
  static const line = Color(0xFF807667);
  static const goldBright = Color(0xFFB48307);

  // Dark surfaces reuse secondaryBackground + cream text for contrast.
  static const darkSurface = Color(0xFF2A261F);
  static const darkSurfaceHigh = Color(0xFF353028);
  static const darkOutline = Color(0xFF9A9184);
}

/// App-wide light / dark Material 3 themes + typed helpers.
abstract final class GudGideTheme {
  /// General companion fill — brand gold in light and dark (square bot).
  static Color botFill(Brightness brightness) => brightness == Brightness.dark
      ? GudGideColors.goldBright
      : GudGideColors.primary;

  /// Travel/agency companion fill — theme info blue family (circle bot).
  /// Why: same ~200° hue as [GudGideColors.info], not a raw sky blue.
  static Color agencyBotFill(Brightness brightness) =>
      brightness == Brightness.dark
          ? GudGideColors.infoBright
          : GudGideColors.info;

  static Color botEye(Brightness brightness) => brightness == Brightness.dark
      ? GudGideColors.secondaryBackground
      : GudGideColors.cream;

  static Color botPupil(Brightness brightness) => brightness == Brightness.dark
      ? GudGideColors.cream
      : GudGideColors.primaryText;

  static ThemeData light() => _build(
        brightness: Brightness.light,
        scheme: const ColorScheme.light(
          primary: GudGideColors.primary,
          onPrimary: GudGideColors.cream,
          primaryContainer: GudGideColors.accentCream,
          onPrimaryContainer: GudGideColors.primaryText,
          secondary: GudGideColors.secondary,
          onSecondary: GudGideColors.cream,
          tertiary: GudGideColors.tertiary,
          onTertiary: GudGideColors.cream,
          surface: GudGideColors.primaryBackground,
          onSurface: GudGideColors.primaryText,
          surfaceContainerHighest: GudGideColors.accentSoft,
          onSurfaceVariant: GudGideColors.secondary,
          outline: GudGideColors.line,
          outlineVariant: GudGideColors.alternate,
          error: GudGideColors.error,
          onError: GudGideColors.cream,
        ),
        scaffold: GudGideColors.accentSoft,
        appBarBg: GudGideColors.accentSoft,
        navBg: GudGideColors.cream,
        inputFill: GudGideColors.primaryBackground,
        bubbleAi: GudGideColors.primaryBackground,
        bubbleUser: GudGideColors.accentCream,
      );

  static ThemeData dark() => _build(
        brightness: Brightness.dark,
        scheme: const ColorScheme.dark(
          primary: GudGideColors.goldBright,
          onPrimary: GudGideColors.secondaryBackground,
          primaryContainer: GudGideColors.primary,
          onPrimaryContainer: GudGideColors.cream,
          secondary: GudGideColors.alternate,
          onSecondary: GudGideColors.secondaryBackground,
          tertiary: GudGideColors.tertiary,
          onTertiary: GudGideColors.cream,
          surface: GudGideColors.secondaryBackground,
          onSurface: GudGideColors.cream,
          surfaceContainerHighest: GudGideColors.darkSurface,
          onSurfaceVariant: GudGideColors.accentCream,
          outline: GudGideColors.darkOutline,
          outlineVariant: GudGideColors.line,
          error: GudGideColors.error,
          onError: GudGideColors.cream,
        ),
        scaffold: GudGideColors.secondaryBackground,
        appBarBg: GudGideColors.secondaryBackground,
        navBg: GudGideColors.darkSurface,
        inputFill: GudGideColors.darkSurface,
        bubbleAi: GudGideColors.darkSurface,
        bubbleUser: GudGideColors.primary,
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
    final body = GudGideTypography.applyBodyTheme(
      base.textTheme,
      bodyColor: scheme.onSurface,
    );

    return base.copyWith(
      textTheme: body.copyWith(
        headlineLarge: GudGideTypography.display(
          fontSize: 32,
          fontWeight: FontWeight.w600,
          height: 1.15,
          color: scheme.onSurface,
        ),
        headlineMedium: GudGideTypography.display(
          fontSize: 28,
          fontWeight: FontWeight.w600,
          height: 1.2,
          color: scheme.onSurface,
        ),
        titleLarge: GudGideTypography.display(
          fontSize: 22,
          fontWeight: FontWeight.w600,
          height: 1.2,
          color: scheme.onSurface,
        ),
        titleMedium: GudGideTypography.body(
          fontSize: 16,
          fontWeight: FontWeight.w500,
          color: scheme.onSurface,
        ),
        bodyLarge: GudGideTypography.body(
          fontSize: 16,
          height: 1.4,
          color: scheme.onSurface,
        ),
        bodyMedium: GudGideTypography.body(
          fontSize: 15,
          height: 1.4,
          color: scheme.onSurface,
        ),
        bodySmall: GudGideTypography.body(
          fontSize: 13,
          height: 1.35,
          color: scheme.onSurfaceVariant,
        ),
        labelLarge: GudGideTypography.label(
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
        titleTextStyle: GudGideTypography.display(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: scheme.onSurface,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: navBg,
        indicatorColor: scheme.primary.withValues(alpha: 0.16),
        labelTextStyle: WidgetStatePropertyAll(
          GudGideTypography.label(fontSize: 12, fontWeight: FontWeight.w600),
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
        GudGideChatColors(aiBubble: bubbleAi, userBubble: bubbleUser),
      ],
    );
  }
}

/// Chat bubble colors that differ from generic surface roles.
@immutable
class GudGideChatColors extends ThemeExtension<GudGideChatColors> {
  const GudGideChatColors({
    required this.aiBubble,
    required this.userBubble,
  });

  final Color aiBubble;
  final Color userBubble;

  static GudGideChatColors of(BuildContext context) {
    return Theme.of(context).extension<GudGideChatColors>() ??
        GudGideChatColors(
          aiBubble: Theme.of(context).colorScheme.surface,
          userBubble: Theme.of(context).colorScheme.primaryContainer,
        );
  }

  @override
  GudGideChatColors copyWith({Color? aiBubble, Color? userBubble}) {
    return GudGideChatColors(
      aiBubble: aiBubble ?? this.aiBubble,
      userBubble: userBubble ?? this.userBubble,
    );
  }

  @override
  GudGideChatColors lerp(ThemeExtension<GudGideChatColors>? other, double t) {
    if (other is! GudGideChatColors) return this;
    return GudGideChatColors(
      aiBubble: Color.lerp(aiBubble, other.aiBubble, t)!,
      userBubble: Color.lerp(userBubble, other.userBubble, t)!,
    );
  }
}
