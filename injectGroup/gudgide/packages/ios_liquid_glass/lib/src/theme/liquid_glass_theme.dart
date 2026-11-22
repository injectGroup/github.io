import 'package:flutter/material.dart';

/// Design tokens for the Liquid Glass widgets in this package (colors,
/// layout, blur/shader settings, motion).
///
/// Construct a custom instance and pass it to widgets like
/// [LiquidGlassBottomNav], or use [LiquidGlassTheme.defaultTheme] for the
/// built-in look.
@immutable
class LiquidGlassTheme {
  const LiquidGlassTheme({
    this.activeColor = const Color(0xFF015488),
    this.inactiveColor = const Color(0xFF969696),
    this.glassSurfaceColor = const Color(0xFFFFFFFF),
    this.shadowColor = const Color(0xFF16191D),
    this.activeIndicatorBorderColor = const Color(0x99FFFFFF),
    this.activeIndicatorHighlightColor = const Color(0xCCFFFFFF),
    this.glassFillOpacity = 0.20,
    this.glassOverlayBorderOpacity = 0.90,
    this.shadowPrimaryOpacity = 0.10,
    this.shadowSecondaryOpacity = 0.05,
    this.activeIndicatorFillStartOpacity = 0.08,
    this.activeIndicatorFillMidOpacity = 0.42,
    this.activeIndicatorFillEndOpacity = 0.22,
    this.activeIndicatorShadowOpacity = 0.25,
    this.barHeight = 72,
    this.barHorizontalMargin = 16,
    this.barOuterPaddingTop = 8,
    this.barOuterPaddingBottom = 12,
    this.barInnerPadding = 6,
    this.liquidBarInnerPaddingHorizontal = 8,
    this.liquidBarInnerPaddingVertical = 4,
    this.barBorderWidth = 1,
    this.itemPaddingHorizontalActive = 8,
    this.itemPaddingHorizontalInactive = 4,
    this.itemPaddingVertical = 6,
    this.iconSize = 26,
    this.iconLabelSpacing = 2,
    this.borderRadius = 9999,
    this.liquidBarBorderRadius = 32,
    this.liquidBarContentHeight = 56,
    this.activeIndicatorHeight = 52,
    this.activeIndicatorBorderRadius = 32,
    this.activeIndicatorHorizontalInset = 2,
    this.liquidIndicatorBorderWidth = 1.5,
    this.activeIndicatorShadowBlur = 12,
    this.activeIndicatorHighlightBlur = 8,
    this.shadowPrimaryBlur = 24,
    this.shadowPrimaryOffsetY = 8,
    this.shadowPrimarySpread = -2,
    this.shadowSecondaryBlur = 8,
    this.shadowSecondaryOffsetY = 2,
    this.activeIndicatorShadowOffset = const Offset(0, 4),
    this.activeIndicatorHighlightOffset = const Offset(-2, -2),
    this.labelAnimationDuration = const Duration(milliseconds: 250),
    this.liquidBarAnimationDuration = const Duration(milliseconds: 250),
    this.liquidBarAnimationCurve = Curves.easeOutQuad,
    this.activeIndicatorGradientStops = const [0.0, 0.4, 1.0],
    this.labelFontSize = 10,
    this.activeLabelWeight = FontWeight.w600,
    this.inactiveLabelWeight = FontWeight.w500,
    this.labelFontFamily,
    this.nativeBarContentHeight = 90,
    this.nativeBarOuterPaddingBottom = 0,
    this.nativeTabIconSize = 78,
    this.nativeFabGapAboveBar = 4,
    this.nativeInterfaceStyle,
    this.fallbackTintLight = const Color(0x4DFFFFFF),
    this.fallbackTintDark = const Color(0x4D1C1C1E),
    this.fallbackBorderLight = const Color(0x80FFFFFF),
    this.fallbackBorderDark = const Color(0x33FFFFFF),
    this.fallbackHighlightLight = const Color(0x59FFFFFF),
    this.fallbackHighlightDark = const Color(0x1AFFFFFF),
  });

  /// Built-in default theme.
  static const LiquidGlassTheme defaultTheme = LiquidGlassTheme();

  /// Theme that follows [ThemeData.brightness] (dark/light icon + glass tint).
  factory LiquidGlassTheme.adaptive(
    BuildContext context, {
    double iconSize = 24,
    double labelFontSize = 0,
    double iconLabelSpacing = 0,
  }) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color active = isDark
        ? const Color(0xFFFFFFFF)
        : Theme.of(context).colorScheme.onSurface;
    final Color inactive = active.withValues(alpha: 0.68);
    return LiquidGlassTheme(
      activeColor: active,
      inactiveColor: inactive,
      glassSurfaceColor:
          isDark ? const Color(0xFF000000) : const Color(0xFFFFFFFF),
      iconSize: iconSize,
      labelFontSize: labelFontSize,
      iconLabelSpacing: iconLabelSpacing,
      glassFillOpacity: isDark ? 0.28 : 0.20,
      glassOverlayBorderOpacity: isDark ? 0.22 : 0.35,
      activeIndicatorFillStartOpacity: 0.06,
      activeIndicatorFillMidOpacity: 0.18,
      activeIndicatorFillEndOpacity: 0.10,
      activeIndicatorShadowOpacity: 0.08,
      nativeInterfaceStyle: isDark ? 'dark' : 'light',
    );
  }

  final Color activeColor;
  final Color inactiveColor;
  final Color glassSurfaceColor;
  final Color shadowColor;
  final Color activeIndicatorBorderColor;
  final Color activeIndicatorHighlightColor;

  final double glassFillOpacity;
  final double glassOverlayBorderOpacity;
  final double shadowPrimaryOpacity;
  final double shadowSecondaryOpacity;
  final double activeIndicatorFillStartOpacity;
  final double activeIndicatorFillMidOpacity;
  final double activeIndicatorFillEndOpacity;
  final double activeIndicatorShadowOpacity;

  final double barHeight;
  final double barHorizontalMargin;
  final double barOuterPaddingTop;
  final double barOuterPaddingBottom;
  final double barInnerPadding;
  final double liquidBarInnerPaddingHorizontal;
  final double liquidBarInnerPaddingVertical;
  final double barBorderWidth;
  final double itemPaddingHorizontalActive;
  final double itemPaddingHorizontalInactive;
  final double itemPaddingVertical;
  final double iconSize;
  final double iconLabelSpacing;

  /// Fully rounded pill ends, used by the frosted fallback bar.
  final double borderRadius;

  /// `liquid_glass_renderer` / native surface bar shape radius.
  final double liquidBarBorderRadius;
  final double liquidBarContentHeight;
  final double activeIndicatorHeight;
  final double activeIndicatorBorderRadius;
  final double activeIndicatorHorizontalInset;

  final double liquidIndicatorBorderWidth;
  final double activeIndicatorShadowBlur;
  final double activeIndicatorHighlightBlur;

  final double shadowPrimaryBlur;
  final double shadowPrimaryOffsetY;
  final double shadowPrimarySpread;
  final double shadowSecondaryBlur;
  final double shadowSecondaryOffsetY;
  final Offset activeIndicatorShadowOffset;
  final Offset activeIndicatorHighlightOffset;

  final Duration labelAnimationDuration;
  final Duration liquidBarAnimationDuration;
  final Curve liquidBarAnimationCurve;
  final List<double> activeIndicatorGradientStops;

  final double labelFontSize;
  final FontWeight activeLabelWeight;
  final FontWeight inactiveLabelWeight;

  /// Custom font family for tab labels. Also used by the native tab shell,
  /// which tries `<family>-SemiBold` / `<family>-Medium` PostScript names and
  /// falls back to the system font.
  final String? labelFontFamily;

  /// Native tab shell: height of the floating system tab bar (above the
  /// bottom safe area).
  final double nativeBarContentHeight;

  /// Native tab shell: gap between the bar and the bottom safe area.
  final double nativeBarOuterPaddingBottom;

  /// Native tab shell: pixel size custom PNG tab icons are rendered at
  /// (typically logical icon size × 3 for @3x displays).
  final double nativeTabIconSize;

  /// Native tab shell: gap between a floating action button and the bar (see
  /// `LiquidGlassNativeTabShellFabLocation`).
  final double nativeFabGapAboveBar;

  /// Native tab shell: force the bar's interface style: `'light'`, `'dark'`,
  /// or null to follow the system.
  final String? nativeInterfaceStyle;

  /// Frosted fallback (Android, iOS < 26): translucent fill over the blur in
  /// light appearance. Overridden per surface by `LiquidGlassStyle.plainColor`.
  final Color fallbackTintLight;

  /// Frosted fallback: translucent fill over the blur in dark appearance.
  final Color fallbackTintDark;

  /// Frosted fallback: hairline border color in light appearance.
  final Color fallbackBorderLight;

  /// Frosted fallback: hairline border color in dark appearance.
  final Color fallbackBorderDark;

  /// Frosted fallback: top-edge highlight color in light appearance.
  final Color fallbackHighlightLight;

  /// Frosted fallback: top-edge highlight color in dark appearance.
  final Color fallbackHighlightDark;

  /// The theme provided by the nearest [LiquidGlassThemeScope], or
  /// [defaultTheme] when there is none.
  static LiquidGlassTheme of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<LiquidGlassThemeScope>()
          ?.theme ??
      defaultTheme;

  /// Frosted fallback fill for [brightness].
  Color fallbackTint(Brightness brightness) =>
      brightness == Brightness.dark ? fallbackTintDark : fallbackTintLight;

  /// Frosted fallback border color for [brightness].
  Color fallbackBorder(Brightness brightness) =>
      brightness == Brightness.dark ? fallbackBorderDark : fallbackBorderLight;

  /// Frosted fallback top-highlight color for [brightness].
  Color fallbackHighlight(Brightness brightness) => brightness == Brightness.dark
      ? fallbackHighlightDark
      : fallbackHighlightLight;

  EdgeInsets get barOuterPadding => EdgeInsets.fromLTRB(
    barHorizontalMargin,
    barOuterPaddingTop,
    barHorizontalMargin,
    barOuterPaddingBottom,
  );

  EdgeInsets get liquidBarInnerPadding => EdgeInsets.symmetric(
    horizontal: liquidBarInnerPaddingHorizontal,
    vertical: liquidBarInnerPaddingVertical,
  );

  /// Alignment x-offset (-1..1) of the sliding indicator for [index] of
  /// [itemCount] evenly-spaced items.
  double tabAlignment(int index, int itemCount) {
    if (itemCount <= 1) return 0;
    return -1 + (index * 2 / (itemCount - 1));
  }

  List<BoxShadow> get barDropShadows => [
    BoxShadow(
      color: shadowColor.withValues(alpha: shadowPrimaryOpacity),
      blurRadius: shadowPrimaryBlur,
      offset: Offset(0, shadowPrimaryOffsetY),
      spreadRadius: shadowPrimarySpread,
    ),
    BoxShadow(
      color: shadowColor.withValues(alpha: shadowSecondaryOpacity),
      blurRadius: shadowSecondaryBlur,
      offset: Offset(0, shadowSecondaryOffsetY),
    ),
  ];

  BoxDecoration activeIndicatorDecoration(Color resolvedActiveColor) =>
      BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            resolvedActiveColor.withValues(
              alpha: activeIndicatorFillStartOpacity,
            ),
            glassSurfaceColor.withValues(alpha: activeIndicatorFillMidOpacity),
            glassSurfaceColor.withValues(alpha: activeIndicatorFillEndOpacity),
          ],
          stops: activeIndicatorGradientStops,
        ),
        border: Border.all(
          color: activeIndicatorBorderColor,
          width: liquidIndicatorBorderWidth,
        ),
        boxShadow: [
          BoxShadow(
            color: resolvedActiveColor.withValues(
              alpha: activeIndicatorShadowOpacity,
            ),
            blurRadius: activeIndicatorShadowBlur,
            offset: activeIndicatorShadowOffset,
          ),
          BoxShadow(
            color: activeIndicatorHighlightColor,
            blurRadius: activeIndicatorHighlightBlur,
            offset: activeIndicatorHighlightOffset,
          ),
        ],
        borderRadius: BorderRadius.circular(activeIndicatorBorderRadius),
      );

  /// Total height the native tab shell occupies above the bottom safe area.
  double get nativeShellHeightAboveSafeArea =>
      nativeBarContentHeight + nativeBarOuterPaddingBottom;

  /// Bottom offset for a FAB floating above the native tab bar.
  double get nativeFabBottomOffset =>
      nativeShellHeightAboveSafeArea + nativeFabGapAboveBar;

  /// Bottom inset for scrollable content so it clears the Flutter-drawn bar.
  double contentBottomInset(BuildContext context) =>
      barOuterPaddingTop +
      barHeight +
      barOuterPaddingBottom +
      MediaQuery.paddingOf(context).bottom +
      16;

  /// Bottom inset for scrollable content so it clears the native tab shell.
  double nativeShellBottomInset(BuildContext context) =>
      nativeShellHeightAboveSafeArea + MediaQuery.paddingOf(context).bottom + 16;

  /// Theme payload sent to the native iOS tab shell — mirrors the Flutter
  /// bar's look (colors, typography, geometry).
  Map<String, dynamic> get nativeShellChannelTheme => {
    'activeColor': activeColor.toARGB32(),
    'inactiveColor': inactiveColor.toARGB32(),
    'labelFontSize': labelFontSize,
    'activeFontWeight': activeLabelWeight.value,
    'inactiveFontWeight': inactiveLabelWeight.value,
    'fontFamily': labelFontFamily,
    'iconSize': nativeTabIconSize,
    'glassFillOpacity': glassFillOpacity,
    'barCornerRadius': liquidBarBorderRadius,
    'barContentHeight': nativeBarContentHeight,
    'barOuterPaddingTop': barOuterPaddingTop,
    'barOuterPaddingBottom': nativeBarOuterPaddingBottom,
    'barHorizontalMargin': barHorizontalMargin,
    'interfaceStyle': nativeInterfaceStyle,
  };

  LiquidGlassTheme copyWith({
    Color? activeColor,
    Color? inactiveColor,
    Color? glassSurfaceColor,
    Color? shadowColor,
    Color? activeIndicatorBorderColor,
    Color? activeIndicatorHighlightColor,
    double? glassFillOpacity,
    double? glassOverlayBorderOpacity,
    double? shadowPrimaryOpacity,
    double? shadowSecondaryOpacity,
    double? activeIndicatorFillStartOpacity,
    double? activeIndicatorFillMidOpacity,
    double? activeIndicatorFillEndOpacity,
    double? activeIndicatorShadowOpacity,
    double? barHeight,
    double? barHorizontalMargin,
    double? barOuterPaddingTop,
    double? barOuterPaddingBottom,
    double? barInnerPadding,
    double? liquidBarInnerPaddingHorizontal,
    double? liquidBarInnerPaddingVertical,
    double? barBorderWidth,
    double? itemPaddingHorizontalActive,
    double? itemPaddingHorizontalInactive,
    double? itemPaddingVertical,
    double? iconSize,
    double? iconLabelSpacing,
    double? borderRadius,
    double? liquidBarBorderRadius,
    double? liquidBarContentHeight,
    double? activeIndicatorHeight,
    double? activeIndicatorBorderRadius,
    double? activeIndicatorHorizontalInset,
    double? liquidIndicatorBorderWidth,
    double? activeIndicatorShadowBlur,
    double? activeIndicatorHighlightBlur,
    double? shadowPrimaryBlur,
    double? shadowPrimaryOffsetY,
    double? shadowPrimarySpread,
    double? shadowSecondaryBlur,
    double? shadowSecondaryOffsetY,
    Offset? activeIndicatorShadowOffset,
    Offset? activeIndicatorHighlightOffset,
    Duration? labelAnimationDuration,
    Duration? liquidBarAnimationDuration,
    Curve? liquidBarAnimationCurve,
    List<double>? activeIndicatorGradientStops,
    double? labelFontSize,
    FontWeight? activeLabelWeight,
    FontWeight? inactiveLabelWeight,
    String? labelFontFamily,
    double? nativeBarContentHeight,
    double? nativeBarOuterPaddingBottom,
    double? nativeTabIconSize,
    double? nativeFabGapAboveBar,
    String? nativeInterfaceStyle,
    Color? fallbackTintLight,
    Color? fallbackTintDark,
    Color? fallbackBorderLight,
    Color? fallbackBorderDark,
    Color? fallbackHighlightLight,
    Color? fallbackHighlightDark,
  }) {
    return LiquidGlassTheme(
      activeColor: activeColor ?? this.activeColor,
      inactiveColor: inactiveColor ?? this.inactiveColor,
      glassSurfaceColor: glassSurfaceColor ?? this.glassSurfaceColor,
      shadowColor: shadowColor ?? this.shadowColor,
      activeIndicatorBorderColor:
          activeIndicatorBorderColor ?? this.activeIndicatorBorderColor,
      activeIndicatorHighlightColor:
          activeIndicatorHighlightColor ?? this.activeIndicatorHighlightColor,
      glassFillOpacity: glassFillOpacity ?? this.glassFillOpacity,
      glassOverlayBorderOpacity:
          glassOverlayBorderOpacity ?? this.glassOverlayBorderOpacity,
      shadowPrimaryOpacity: shadowPrimaryOpacity ?? this.shadowPrimaryOpacity,
      shadowSecondaryOpacity:
          shadowSecondaryOpacity ?? this.shadowSecondaryOpacity,
      activeIndicatorFillStartOpacity:
          activeIndicatorFillStartOpacity ??
          this.activeIndicatorFillStartOpacity,
      activeIndicatorFillMidOpacity:
          activeIndicatorFillMidOpacity ?? this.activeIndicatorFillMidOpacity,
      activeIndicatorFillEndOpacity:
          activeIndicatorFillEndOpacity ?? this.activeIndicatorFillEndOpacity,
      activeIndicatorShadowOpacity:
          activeIndicatorShadowOpacity ?? this.activeIndicatorShadowOpacity,
      barHeight: barHeight ?? this.barHeight,
      barHorizontalMargin: barHorizontalMargin ?? this.barHorizontalMargin,
      barOuterPaddingTop: barOuterPaddingTop ?? this.barOuterPaddingTop,
      barOuterPaddingBottom:
          barOuterPaddingBottom ?? this.barOuterPaddingBottom,
      barInnerPadding: barInnerPadding ?? this.barInnerPadding,
      liquidBarInnerPaddingHorizontal:
          liquidBarInnerPaddingHorizontal ??
          this.liquidBarInnerPaddingHorizontal,
      liquidBarInnerPaddingVertical:
          liquidBarInnerPaddingVertical ?? this.liquidBarInnerPaddingVertical,
      barBorderWidth: barBorderWidth ?? this.barBorderWidth,
      itemPaddingHorizontalActive:
          itemPaddingHorizontalActive ?? this.itemPaddingHorizontalActive,
      itemPaddingHorizontalInactive:
          itemPaddingHorizontalInactive ?? this.itemPaddingHorizontalInactive,
      itemPaddingVertical: itemPaddingVertical ?? this.itemPaddingVertical,
      iconSize: iconSize ?? this.iconSize,
      iconLabelSpacing: iconLabelSpacing ?? this.iconLabelSpacing,
      borderRadius: borderRadius ?? this.borderRadius,
      liquidBarBorderRadius:
          liquidBarBorderRadius ?? this.liquidBarBorderRadius,
      liquidBarContentHeight:
          liquidBarContentHeight ?? this.liquidBarContentHeight,
      activeIndicatorHeight:
          activeIndicatorHeight ?? this.activeIndicatorHeight,
      activeIndicatorBorderRadius:
          activeIndicatorBorderRadius ?? this.activeIndicatorBorderRadius,
      activeIndicatorHorizontalInset:
          activeIndicatorHorizontalInset ??
          this.activeIndicatorHorizontalInset,
      liquidIndicatorBorderWidth:
          liquidIndicatorBorderWidth ?? this.liquidIndicatorBorderWidth,
      activeIndicatorShadowBlur:
          activeIndicatorShadowBlur ?? this.activeIndicatorShadowBlur,
      activeIndicatorHighlightBlur:
          activeIndicatorHighlightBlur ?? this.activeIndicatorHighlightBlur,
      shadowPrimaryBlur: shadowPrimaryBlur ?? this.shadowPrimaryBlur,
      shadowPrimaryOffsetY: shadowPrimaryOffsetY ?? this.shadowPrimaryOffsetY,
      shadowPrimarySpread: shadowPrimarySpread ?? this.shadowPrimarySpread,
      shadowSecondaryBlur: shadowSecondaryBlur ?? this.shadowSecondaryBlur,
      shadowSecondaryOffsetY:
          shadowSecondaryOffsetY ?? this.shadowSecondaryOffsetY,
      activeIndicatorShadowOffset:
          activeIndicatorShadowOffset ?? this.activeIndicatorShadowOffset,
      activeIndicatorHighlightOffset:
          activeIndicatorHighlightOffset ??
          this.activeIndicatorHighlightOffset,
      labelAnimationDuration:
          labelAnimationDuration ?? this.labelAnimationDuration,
      liquidBarAnimationDuration:
          liquidBarAnimationDuration ?? this.liquidBarAnimationDuration,
      liquidBarAnimationCurve:
          liquidBarAnimationCurve ?? this.liquidBarAnimationCurve,
      activeIndicatorGradientStops:
          activeIndicatorGradientStops ?? this.activeIndicatorGradientStops,
      labelFontSize: labelFontSize ?? this.labelFontSize,
      activeLabelWeight: activeLabelWeight ?? this.activeLabelWeight,
      inactiveLabelWeight: inactiveLabelWeight ?? this.inactiveLabelWeight,
      labelFontFamily: labelFontFamily ?? this.labelFontFamily,
      nativeBarContentHeight:
          nativeBarContentHeight ?? this.nativeBarContentHeight,
      nativeBarOuterPaddingBottom:
          nativeBarOuterPaddingBottom ?? this.nativeBarOuterPaddingBottom,
      nativeTabIconSize: nativeTabIconSize ?? this.nativeTabIconSize,
      nativeFabGapAboveBar: nativeFabGapAboveBar ?? this.nativeFabGapAboveBar,
      nativeInterfaceStyle: nativeInterfaceStyle ?? this.nativeInterfaceStyle,
      fallbackTintLight: fallbackTintLight ?? this.fallbackTintLight,
      fallbackTintDark: fallbackTintDark ?? this.fallbackTintDark,
      fallbackBorderLight: fallbackBorderLight ?? this.fallbackBorderLight,
      fallbackBorderDark: fallbackBorderDark ?? this.fallbackBorderDark,
      fallbackHighlightLight:
          fallbackHighlightLight ?? this.fallbackHighlightLight,
      fallbackHighlightDark:
          fallbackHighlightDark ?? this.fallbackHighlightDark,
    );
  }
}

/// Provides a [LiquidGlassTheme] to the glass surfaces and buttons below it
/// (read with [LiquidGlassTheme.of]) — e.g. to restyle the frosted fallback
/// app-wide:
///
/// ```dart
/// LiquidGlassThemeScope(
///   theme: const LiquidGlassTheme(fallbackTintDark: Color(0x66000000)),
///   child: child,
/// )
/// ```
class LiquidGlassThemeScope extends InheritedWidget {
  const LiquidGlassThemeScope({
    required this.theme,
    required super.child,
    super.key,
  });

  final LiquidGlassTheme theme;

  @override
  bool updateShouldNotify(LiquidGlassThemeScope oldWidget) =>
      theme != oldWidget.theme;
}
