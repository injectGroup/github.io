import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/typography.dart';

/// Soft chrome copy — page titles, section labels, guideline intros.
///
/// Why: secondary headers/descriptions should nearly blend with the scaffold so
/// nametags, messages, and actionable content read as the primary focus.
abstract final class GudGideChromeText {
  /// Soft blend of [ColorScheme.onSurfaceVariant] onto [ColorScheme.surface].
  ///
  /// Why: dark mode used the same 0.42 alpha as light, which muddied chrome to
  /// ~2.9:1 on `surfaceContainerLowest` cards — titles looked “light” and vanished.
  /// Dark keeps a stronger blend (near onSurfaceVariant) so soft chrome stays
  /// secondary but still clears ~WCAG AA on cards and scaffolds.
  static double blendAlpha(Brightness brightness) =>
      brightness == Brightness.dark ? 0.88 : 0.42;

  /// Near-background but still readable (~WCAG AA for body / section labels).
  static Color color(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Color.alphaBlend(
      scheme.onSurfaceVariant.withValues(alpha: blendAlpha(theme.brightness)),
      scheme.surface,
    );
  }

  static TextStyle? pageTitle(BuildContext context) =>
      Theme.of(context).textTheme.titleLarge?.copyWith(
            color: color(context),
            fontWeight: FontWeight.w600,
          );

  static TextStyle? sectionTitle(BuildContext context) =>
      Theme.of(context).textTheme.titleMedium?.copyWith(
            color: color(context),
            fontWeight: FontWeight.w600,
          );

  static TextStyle? description(BuildContext context) =>
      Theme.of(context).textTheme.bodySmall?.copyWith(
            color: color(context),
            height: 1.35,
          );

  static TextStyle? body(BuildContext context) =>
      Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: color(context),
            height: 1.4,
          );
}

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
  static const errorContainerLight = Color(0xFFF9DEDC);
  static const errorContainerDark = Color(0xFF93000A);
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
  /// Muted cream for secondary labels on dark surfaces (not full accentCream).
  /// Why: one step brighter than the prior #C9BBA8 so nav/inactive chrome and
  /// bodySmall stay readable on darkSurface without competing with onSurface.
  static const darkMutedText = Color(0xFFD4C6B2);
  /// Soft earth wash for light tonal / secondary containers.
  static const secondaryContainerLight = Color(0xFFEDE4D6);
  /// Raised earth panel for dark tonal / secondary containers.
  static const secondaryContainerDark = Color(0xFF3F382E);
  /// Soft sage wash for light tertiary containers.
  static const tertiaryContainerLight = Color(0xFFD7E3D1);
  /// Raised sage panel for dark tertiary containers.
  static const tertiaryContainerDark = Color(0xFF354632);

  /// Silver+ Profile hero wash (goldWash) — light.
  static const profileAccentGoldWashLight = Color(0x33C9A227);
  /// Silver+ Profile hero wash (goldWash) — dark.
  static const profileAccentGoldWashDark = Color(0x33B48307);
  /// Silver+ Profile hero wash (sage) — light.
  static const profileAccentSageWashLight = Color(0x33D7E3D1);
  /// Silver+ Profile hero wash (sage) — dark.
  static const profileAccentSageWashDark = Color(0x33354632);
}

/// Soft Profile hero wash for a Silver+ [profileAccent] id.
///
/// Returns null for `standard` so the scaffold background stays unchanged.
Color? profileAccentWashColor(
  String accent, {
  required Brightness brightness,
}) {
  final dark = brightness == Brightness.dark;
  switch (accent.trim()) {
    case 'goldWash':
      return dark
          ? GudGideColors.profileAccentGoldWashDark
          : GudGideColors.profileAccentGoldWashLight;
    case 'sage':
      return dark
          ? GudGideColors.profileAccentSageWashDark
          : GudGideColors.profileAccentSageWashLight;
    default:
      return null;
  }
}

/// Phone-first type / touch scale (~iOS 17pt body, comfortable inputs).
///
/// Why: named tokens so unit tests can assert sizes without Google Fonts I/O
/// (full [GudGideTheme.light] / [dark] pulls Inter/Outfit/Roboto).
abstract final class GudGideTypeScale {
  static const body = 17.0;
  static const bodySmall = 15.0;
  static const titleSmall = 15.0;
  static const labelLarge = 15.0;
  static const navLabel = 13.0;
  static const appBarTitle = 22.0;
  static const chipLabel = 15.0;
  static const snackBar = 15.0;
  static const listSubtitle = 15.0;
  static const buttonVerticalPadding = 16.0;
  static const inputContentPadding =
      EdgeInsets.symmetric(horizontal: 16, vertical: 16);
}

/// App-wide light / dark Material 3 themes + typed helpers.
abstract final class GudGideTheme {
  /// Brand accent for the active brightness — same role as [ColorScheme.primary].
  ///
  /// Why: shell LiquidGlass, rails, and gold strips must not hardcode the light
  /// brown [GudGideColors.primary] in dark mode (near-invisible on darkSurface).
  static Color brandAccent(Brightness brightness) =>
      brightness == Brightness.dark
          ? GudGideColors.goldBright
          : GudGideColors.primary;

  /// [brandAccent] for the ambient [ThemeData.brightness].
  static Color brandAccentOf(BuildContext context) =>
      brandAccent(Theme.of(context).brightness);

  /// True when [fill] reads as a light panel under dark ambient chrome.
  ///
  /// Why: white customer bubbles and cream heroes need [forceLightSurface] so
  /// inherited cream `onSurface` does not paint light-on-light.
  static bool isLightFill(Color fill) => fill.computeLuminance() > 0.55;

  /// Re-pairs light fills under a dark ambient theme; otherwise returns [child].
  static Widget surfaceAware({
    required BuildContext context,
    required Color fill,
    required Widget child,
  }) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (!dark || !isLightFill(fill)) return child;
    return forceLightSurface(context: context, child: child);
  }

  /// General companion fill — brand gold in light and dark (square bot).
  static Color botFill(Brightness brightness) => brandAccent(brightness);

  /// Travel/agency companion fill — theme info blue family (circle bot).
  /// Why: same ~200° hue as [GudGideColors.info], not a raw sky blue.
  static Color agencyBotFill(Brightness brightness) =>
      brightness == Brightness.dark
          ? GudGideColors.infoBright
          : GudGideColors.info;

  /// Grok-style black pill eyes on the glossy shell (both themes).
  static Color botEye(Brightness brightness) => const Color(0xFF141210);

  /// Legacy pupil token — pills are solid now; kept for any residual callers.
  static Color botPupil(Brightness brightness) => botEye(brightness);

  /// Light ColorScheme only — safe to assert in unit tests without font I/O.
  static const lightScheme = ColorScheme.light(
    primary: GudGideColors.primary,
    onPrimary: GudGideColors.cream,
    primaryContainer: GudGideColors.accentCream,
    onPrimaryContainer: GudGideColors.primaryText,
    secondary: GudGideColors.secondary,
    onSecondary: GudGideColors.cream,
    secondaryContainer: GudGideColors.secondaryContainerLight,
    onSecondaryContainer: GudGideColors.primaryText,
    tertiary: GudGideColors.tertiary,
    onTertiary: GudGideColors.cream,
    tertiaryContainer: GudGideColors.tertiaryContainerLight,
    onTertiaryContainer: GudGideColors.primaryText,
    error: GudGideColors.error,
    onError: GudGideColors.cream,
    errorContainer: GudGideColors.errorContainerLight,
    onErrorContainer: GudGideColors.error,
    surface: GudGideColors.primaryBackground,
    onSurface: GudGideColors.primaryText,
    surfaceDim: GudGideColors.accentSoft,
    surfaceBright: GudGideColors.primaryBackground,
    surfaceContainerLowest: GudGideColors.primaryBackground,
    surfaceContainerLow: GudGideColors.cream,
    surfaceContainer: GudGideColors.accentSoft,
    surfaceContainerHigh: GudGideColors.secondaryContainerLight,
    surfaceContainerHighest: GudGideColors.accentSoft,
    onSurfaceVariant: GudGideColors.secondary,
    outline: GudGideColors.line,
    outlineVariant: GudGideColors.alternate,
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    inverseSurface: GudGideColors.secondaryBackground,
    onInverseSurface: GudGideColors.cream,
    inversePrimary: GudGideColors.goldBright,
    surfaceTint: GudGideColors.primary,
  );

  /// Dark ColorScheme only — safe to assert in unit tests without font I/O.
  static const darkScheme = ColorScheme.dark(
    primary: GudGideColors.goldBright,
    onPrimary: GudGideColors.secondaryBackground,
    primaryContainer: GudGideColors.primary,
    onPrimaryContainer: GudGideColors.cream,
    secondary: GudGideColors.alternate,
    onSecondary: GudGideColors.secondaryBackground,
    secondaryContainer: GudGideColors.secondaryContainerDark,
    onSecondaryContainer: GudGideColors.cream,
    tertiary: GudGideColors.tertiary,
    onTertiary: GudGideColors.cream,
    tertiaryContainer: GudGideColors.tertiaryContainerDark,
    onTertiaryContainer: GudGideColors.cream,
    error: GudGideColors.error,
    onError: GudGideColors.cream,
    errorContainer: GudGideColors.errorContainerDark,
    onErrorContainer: GudGideColors.cream,
    surface: GudGideColors.secondaryBackground,
    onSurface: GudGideColors.cream,
    surfaceDim: GudGideColors.secondaryBackground,
    surfaceBright: GudGideColors.darkSurfaceHigh,
    surfaceContainerLowest: Color(0xFF16130F),
    surfaceContainerLow: GudGideColors.secondaryBackground,
    surfaceContainer: GudGideColors.darkSurface,
    surfaceContainerHigh: GudGideColors.darkSurfaceHigh,
    surfaceContainerHighest: GudGideColors.darkSurfaceHigh,
    onSurfaceVariant: GudGideColors.darkMutedText,
    outline: GudGideColors.darkOutline,
    outlineVariant: GudGideColors.line,
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    inverseSurface: GudGideColors.cream,
    onInverseSurface: GudGideColors.secondaryBackground,
    inversePrimary: GudGideColors.primary,
    surfaceTint: GudGideColors.goldBright,
  );

  // Why: bubble fill matches avatar — General gold, Agency info blue;
  // customer stays white / black so humans read as neutral.
  static const lightChat = GudGideChatColors(
    aiBubble: GudGideColors.primary,
    onAiBubble: GudGideColors.primaryBackground,
    agencyBubble: GudGideColors.info,
    onAgencyBubble: GudGideColors.primaryBackground,
    userBubble: GudGideColors.primaryBackground,
    onUserBubble: GudGideColors.primaryText,
  );

  static const darkChat = GudGideChatColors(
    aiBubble: GudGideColors.goldBright,
    onAiBubble: GudGideColors.primaryBackground,
    agencyBubble: GudGideColors.infoBright,
    onAgencyBubble: GudGideColors.primaryBackground,
    userBubble: GudGideColors.primaryBackground,
    onUserBubble: GudGideColors.primaryText,
  );

  static ThemeData light() => _build(
        brightness: Brightness.light,
        scheme: lightScheme,
        scaffold: GudGideColors.accentSoft,
        appBarBg: GudGideColors.accentSoft,
        navBg: GudGideColors.cream,
        inputFill: GudGideColors.primaryBackground,
        chat: lightChat,
      );

  static ThemeData dark() => _build(
        brightness: Brightness.dark,
        scheme: darkScheme,
        scaffold: GudGideColors.secondaryBackground,
        appBarBg: GudGideColors.secondaryBackground,
        navBg: GudGideColors.darkSurface,
        inputFill: GudGideColors.darkSurface,
        chat: darkChat,
      );

  /// Re-pairs text/icons to the light scheme when a subtree paints a light fill
  /// while the ambient app theme is dark (cream heroes, light panels).
  ///
  /// Why: inherited `onSurface` stays cream in dark mode; without this override
  /// cream-on-cream copy on forced-light cards is nearly invisible. Mirrors
  /// component-specific light surfaces that must not inherit page dark tokens.
  static Widget forceLightSurface({
    required BuildContext context,
    required Widget child,
  }) {
    final parent = Theme.of(context);
    if (parent.brightness == Brightness.light) return child;
    final scheme = lightScheme;
    return Theme(
      data: parent.copyWith(
        brightness: Brightness.light,
        colorScheme: scheme,
        iconTheme: IconThemeData(color: scheme.onSurface),
        primaryIconTheme: IconThemeData(color: scheme.onPrimary),
        textTheme: parent.textTheme.apply(
          bodyColor: scheme.onSurface,
          displayColor: scheme.onSurface,
        ),
        primaryTextTheme: parent.primaryTextTheme.apply(
          bodyColor: scheme.onSurface,
          displayColor: scheme.onSurface,
        ),
        listTileTheme: ListTileThemeData(
          iconColor: scheme.onSurfaceVariant,
          textColor: scheme.onSurface,
          subtitleTextStyle: GudGideTypography.body(
            fontSize: GudGideTypeScale.listSubtitle,
            color: scheme.onSurfaceVariant,
          ),
        ),
      ),
      child: IconTheme.merge(
        data: IconThemeData(color: scheme.onSurface),
        child: DefaultTextStyle.merge(
          style: TextStyle(color: scheme.onSurface),
          child: child,
        ),
      ),
    );
  }

  static ThemeData _build({
    required Brightness brightness,
    required ColorScheme scheme,
    required Color scaffold,
    required Color appBarBg,
    required Color navBg,
    required Color inputFill,
    required GudGideChatColors chat,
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

    // Why: phone-first scale (~iOS 17pt body) so inputs and copy fill mobile
    // screens; keep display headlines as-is for hierarchy.
    final labelStyle = GudGideTypography.label(
      fontSize: GudGideTypeScale.navLabel,
      fontWeight: FontWeight.w600,
      color: scheme.onSurfaceVariant,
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
          fontSize: GudGideTypeScale.body,
          fontWeight: FontWeight.w500,
          color: scheme.onSurface,
        ),
        titleSmall: GudGideTypography.body(
          fontSize: GudGideTypeScale.titleSmall,
          fontWeight: FontWeight.w500,
          color: scheme.onSurface,
        ),
        bodyLarge: GudGideTypography.body(
          fontSize: GudGideTypeScale.body,
          height: 1.4,
          color: scheme.onSurface,
        ),
        bodyMedium: GudGideTypography.body(
          fontSize: GudGideTypeScale.body,
          height: 1.4,
          color: scheme.onSurface,
        ),
        bodySmall: GudGideTypography.body(
          fontSize: GudGideTypeScale.bodySmall,
          height: 1.35,
          color: scheme.onSurfaceVariant,
        ),
        labelLarge: GudGideTypography.label(
          fontSize: GudGideTypeScale.labelLarge,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
          color: scheme.onSurface,
        ),
      ),
      iconTheme: IconThemeData(color: scheme.onSurface),
      primaryIconTheme: IconThemeData(color: scheme.onPrimary),
      appBarTheme: AppBarTheme(
        backgroundColor: appBarBg,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: GudGideTypography.display(
          fontSize: GudGideTypeScale.appBarTitle,
          fontWeight: FontWeight.w600,
          color: scheme.onSurface,
        ),
        iconTheme: IconThemeData(color: scheme.onSurface),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: navBg,
        indicatorColor: scheme.primary.withValues(alpha: 0.16),
        surfaceTintColor: Colors.transparent,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? scheme.primary : scheme.onSurfaceVariant,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return labelStyle.copyWith(
            color: selected ? scheme.primary : scheme.onSurfaceVariant,
          );
        }),
      ),
      // Why: foldable / Duo rail must follow the same accent contract as
      // LiquidGlass bottom nav — scheme.primary, never light-only brown.
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: navBg,
        indicatorColor: scheme.primary.withValues(alpha: 0.16),
        selectedIconTheme: IconThemeData(color: scheme.primary),
        unselectedIconTheme: IconThemeData(color: scheme.onSurfaceVariant),
        selectedLabelTextStyle: labelStyle.copyWith(color: scheme.primary),
        unselectedLabelTextStyle:
            labelStyle.copyWith(color: scheme.onSurfaceVariant),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        textStyle: GudGideTypography.body(
          fontSize: GudGideTypeScale.body,
          color: scheme.onSurface,
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: scheme.inverseSurface,
          borderRadius: BorderRadius.circular(8),
        ),
        textStyle: GudGideTypography.body(
          fontSize: GudGideTypeScale.bodySmall,
          color: scheme.onInverseSurface,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          padding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: GudGideTypeScale.buttonVerticalPadding,
          ),
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.onSurface,
          side: BorderSide(color: scheme.outline),
          padding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: GudGideTypeScale.buttonVerticalPadding,
          ),
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: scheme.primary),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: inputFill,
        hintStyle: GudGideTypography.body(
          fontSize: GudGideTypeScale.body,
          color: scheme.onSurfaceVariant,
        ),
        labelStyle: GudGideTypography.body(
          fontSize: GudGideTypeScale.body,
          color: scheme.onSurfaceVariant,
        ),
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
        contentPadding: GudGideTypeScale.inputContentPadding,
      ),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainerHighest,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: scheme.secondaryContainer,
        selectedColor: scheme.primaryContainer,
        disabledColor: scheme.surfaceContainerHighest,
        labelStyle: GudGideTypography.label(
          fontSize: GudGideTypeScale.chipLabel,
          fontWeight: FontWeight.w500,
          color: scheme.onSecondaryContainer,
        ),
        secondaryLabelStyle: GudGideTypography.label(
          fontSize: GudGideTypeScale.chipLabel,
          fontWeight: FontWeight.w500,
          color: scheme.onPrimaryContainer,
        ),
        side: BorderSide(color: scheme.outline.withValues(alpha: 0.35)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: GudGideTypography.body(
          fontSize: GudGideTypeScale.snackBar,
          color: scheme.onInverseSurface,
        ),
        actionTextColor: scheme.inversePrimary,
        behavior: SnackBarBehavior.floating,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: scheme.surfaceContainerHigh,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: GudGideTypography.display(
          fontSize: GudGideTypeScale.appBarTitle,
          fontWeight: FontWeight.w600,
          color: scheme.onSurface,
        ),
        contentTextStyle: GudGideTypography.body(
          fontSize: GudGideTypeScale.body,
          color: scheme.onSurface,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return scheme.onPrimary;
          }
          return scheme.outline;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return scheme.primary;
          }
          return scheme.surfaceContainerHighest;
        }),
        trackOutlineColor: WidgetStatePropertyAll(
          scheme.outline.withValues(alpha: 0.5),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.onSurfaceVariant,
        textColor: scheme.onSurface,
        subtitleTextStyle: GudGideTypography.body(
          fontSize: GudGideTypeScale.listSubtitle,
          color: scheme.onSurfaceVariant,
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: scheme.outline.withValues(alpha: 0.25),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outline.withValues(alpha: 0.35),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
      ),
      extensions: <ThemeExtension<dynamic>>[chat],
    );
  }
}

/// Chat bubble colors that differ from generic surface roles.
///
/// [aiBubble] = General (gold avatar). [agencyBubble] = Agency (blue avatar).
/// [userBubble] = customer / community (white + black text).
@immutable
class GudGideChatColors extends ThemeExtension<GudGideChatColors> {
  const GudGideChatColors({
    required this.aiBubble,
    required this.onAiBubble,
    required this.agencyBubble,
    required this.onAgencyBubble,
    required this.userBubble,
    required this.onUserBubble,
  });

  final Color aiBubble;
  final Color onAiBubble;
  final Color agencyBubble;
  final Color onAgencyBubble;
  final Color userBubble;
  final Color onUserBubble;

  /// Fill for an AI line — Agency blue when [agency], else General gold.
  Color bubbleFor({required bool agency}) =>
      agency ? agencyBubble : aiBubble;

  Color onBubbleFor({required bool agency}) =>
      agency ? onAgencyBubble : onAiBubble;

  static GudGideChatColors of(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Theme.of(context).extension<GudGideChatColors>() ??
        GudGideChatColors(
          aiBubble: scheme.primary,
          onAiBubble: scheme.onPrimary,
          agencyBubble: GudGideColors.info,
          onAgencyBubble: GudGideColors.primaryBackground,
          userBubble: scheme.surface,
          onUserBubble: scheme.onSurface,
        );
  }

  @override
  GudGideChatColors copyWith({
    Color? aiBubble,
    Color? onAiBubble,
    Color? agencyBubble,
    Color? onAgencyBubble,
    Color? userBubble,
    Color? onUserBubble,
  }) {
    return GudGideChatColors(
      aiBubble: aiBubble ?? this.aiBubble,
      onAiBubble: onAiBubble ?? this.onAiBubble,
      agencyBubble: agencyBubble ?? this.agencyBubble,
      onAgencyBubble: onAgencyBubble ?? this.onAgencyBubble,
      userBubble: userBubble ?? this.userBubble,
      onUserBubble: onUserBubble ?? this.onUserBubble,
    );
  }

  @override
  GudGideChatColors lerp(ThemeExtension<GudGideChatColors>? other, double t) {
    if (other is! GudGideChatColors) return this;
    return GudGideChatColors(
      aiBubble: Color.lerp(aiBubble, other.aiBubble, t)!,
      onAiBubble: Color.lerp(onAiBubble, other.onAiBubble, t)!,
      agencyBubble: Color.lerp(agencyBubble, other.agencyBubble, t)!,
      onAgencyBubble: Color.lerp(onAgencyBubble, other.onAgencyBubble, t)!,
      userBubble: Color.lerp(userBubble, other.userBubble, t)!,
      onUserBubble: Color.lerp(onUserBubble, other.onUserBubble, t)!,
    );
  }
}
