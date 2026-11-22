import 'package:flutter/material.dart';

/// Visual variant of Apple's native `UIGlassEffect` (iOS 26+).
enum NativeGlassVariant {
  /// The standard adaptive glass material.
  regular,

  /// A more transparent variant with less inherent tinting.
  clear,
}

/// Light/dark appearance of a glass surface.
///
/// Native glass is a UIKit view: it can't see Flutter's [Theme], so by
/// default ([system]) it follows the OS appearance. Apps with an in-app
/// light/dark setting should use [theme], or force [light] / [dark].
///
/// iOS 26 glass also adapts to the brightness of the content behind it:
/// after a theme switch it eases toward the new page with the system's own
/// transition, and small controls asked to be dark over a light backdrop
/// settle back to light glass within a second.
enum LiquidGlassInterfaceStyle {
  /// Native glass follows the OS appearance (UIKit's default). The Flutter
  /// fallback follows the ambient [Theme] brightness.
  system,

  /// Every tier follows the ambient [Theme] brightness — including when an
  /// in-app theme setting differs from the OS appearance.
  theme,

  /// Always light glass.
  light,

  /// Always dark glass.
  dark,
}

/// Appearance configuration for a glass surface.
///
/// - **Native tier (iOS 26+)** — [nativeVariant], [nativeTintColor], and
///   [nativeInterfaceStyle] configure the real `UIGlassEffect` platform
///   view. Changes are applied to the live view; it is never recreated.
/// - **Non-native** — [frostedFallback] (the default) draws a translucent
///   `BackdropFilter` blur with a hairline border and a top highlight, in
///   the light/dark colors of `LiquidGlassTheme`. Set [frostedFallback] to
///   false for a solid [plainColor] fill.
@immutable
class LiquidGlassStyle {
  const LiquidGlassStyle({
    this.nativeVariant = NativeGlassVariant.regular,
    @Deprecated(_nativeInteractiveDeprecation) this.nativeInteractive = true,
    this.nativeTintColor,
    this.nativeInterfaceStyle = LiquidGlassInterfaceStyle.system,
    this.plainColor,
    this.frostedFallback = true,
    this.frostedBlurSigma = 20,
    this.frostedTintOpacity = 1.0,
    this.frostedBorderWidth,
    this.frostedHighlight = true,
  });

  static const String _nativeInteractiveDeprecation =
      'Has no visible effect: Flutter receives the touches, so the native '
      'view never does and UIGlassEffect.isInteractive cannot animate. '
      'Press feedback comes from the Flutter button. Removed in 1.0.';

  /// Built-in default look shared by all glass widgets in this package.
  static const LiquidGlassStyle defaultStyle = LiquidGlassStyle();

  /// Native tier: which `UIGlassEffect` style to use.
  final NativeGlassVariant nativeVariant;

  /// Native tier: forwarded to `UIGlassEffect.isInteractive`.
  @Deprecated(_nativeInteractiveDeprecation)
  final bool nativeInteractive;

  /// Native tier: optional `UIGlassEffect.tintColor`. When null (default)
  /// the system material's own adaptive coloring is used.
  final Color? nativeTintColor;

  /// Light/dark appearance. Native glass receives it as
  /// `overrideUserInterfaceStyle`; the frosted fallback picks its light or
  /// dark colors from it. Defaults to [LiquidGlassInterfaceStyle.system].
  final LiquidGlassInterfaceStyle nativeInterfaceStyle;

  /// Fallback tint. With [frostedFallback] it tints the blur (scaled by
  /// [frostedTintOpacity]); when null, the translucent light/dark tint from
  /// `LiquidGlassTheme` is used. Without [frostedFallback] it is the solid
  /// fill; when null, the theme's `colorScheme.surface`.
  final Color? plainColor;

  /// When native glass is unavailable, draw translucent frosted glass
  /// (default) instead of an opaque [plainColor] fill.
  final bool frostedFallback;

  /// Blur sigma for [frostedFallback].
  final double frostedBlurSigma;

  /// Multiplier applied to the frosted tint's alpha.
  final double frostedTintOpacity;

  /// Border width for [frostedFallback]. Null (default) draws a one-pixel
  /// hairline; 0 draws no border.
  final double? frostedBorderWidth;

  /// Whether [frostedFallback] draws a soft highlight along its top edge.
  final bool frostedHighlight;

  /// The solid fallback fill resolved in [context].
  Color resolvePlainColor(BuildContext context) =>
      plainColor ?? Theme.of(context).colorScheme.surface;

  /// The brightness Flutter-drawn fallbacks render with in [context].
  Brightness resolveBrightness(BuildContext context) =>
      switch (nativeInterfaceStyle) {
        LiquidGlassInterfaceStyle.light => Brightness.light,
        LiquidGlassInterfaceStyle.dark => Brightness.dark,
        LiquidGlassInterfaceStyle.system ||
        LiquidGlassInterfaceStyle.theme => Theme.of(context).brightness,
      };

  /// The interface style sent to native glass in [context]: `'light'`,
  /// `'dark'`, or null to follow the system.
  String? resolveNativeInterfaceStyle(BuildContext context) =>
      switch (nativeInterfaceStyle) {
        LiquidGlassInterfaceStyle.system => null,
        LiquidGlassInterfaceStyle.theme => Theme.of(context).brightness.name,
        LiquidGlassInterfaceStyle.light => 'light',
        LiquidGlassInterfaceStyle.dark => 'dark',
      };

  LiquidGlassStyle copyWith({
    NativeGlassVariant? nativeVariant,
    @Deprecated(_nativeInteractiveDeprecation) bool? nativeInteractive,
    Color? nativeTintColor,
    LiquidGlassInterfaceStyle? nativeInterfaceStyle,
    Color? plainColor,
    bool? frostedFallback,
    double? frostedBlurSigma,
    double? frostedTintOpacity,
    double? frostedBorderWidth,
    bool? frostedHighlight,
  }) {
    return LiquidGlassStyle(
      nativeVariant: nativeVariant ?? this.nativeVariant,
      // ignore: deprecated_member_use_from_same_package
      nativeInteractive: nativeInteractive ?? this.nativeInteractive,
      nativeTintColor: nativeTintColor ?? this.nativeTintColor,
      nativeInterfaceStyle: nativeInterfaceStyle ?? this.nativeInterfaceStyle,
      plainColor: plainColor ?? this.plainColor,
      frostedFallback: frostedFallback ?? this.frostedFallback,
      frostedBlurSigma: frostedBlurSigma ?? this.frostedBlurSigma,
      frostedTintOpacity: frostedTintOpacity ?? this.frostedTintOpacity,
      frostedBorderWidth: frostedBorderWidth ?? this.frostedBorderWidth,
      frostedHighlight: frostedHighlight ?? this.frostedHighlight,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is LiquidGlassStyle &&
        other.nativeVariant == nativeVariant &&
        // ignore: deprecated_member_use_from_same_package
        other.nativeInteractive == nativeInteractive &&
        other.nativeTintColor == nativeTintColor &&
        other.nativeInterfaceStyle == nativeInterfaceStyle &&
        other.plainColor == plainColor &&
        other.frostedFallback == frostedFallback &&
        other.frostedBlurSigma == frostedBlurSigma &&
        other.frostedTintOpacity == frostedTintOpacity &&
        other.frostedBorderWidth == frostedBorderWidth &&
        other.frostedHighlight == frostedHighlight;
  }

  @override
  int get hashCode => Object.hash(
    nativeVariant,
    // ignore: deprecated_member_use_from_same_package
    nativeInteractive,
    nativeTintColor,
    nativeInterfaceStyle,
    plainColor,
    frostedFallback,
    frostedBlurSigma,
    frostedTintOpacity,
    frostedBorderWidth,
    frostedHighlight,
  );
}
