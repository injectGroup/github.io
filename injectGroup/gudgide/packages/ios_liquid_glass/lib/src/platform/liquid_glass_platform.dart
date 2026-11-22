import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;

import 'os_version_stub.dart' if (dart.library.io) 'os_version_io.dart'
    as os_version;

/// First iOS version that ships Apple's native Liquid Glass material.
const int firstNativeLiquidGlassIosVersion = 26;

/// Which rendering tier a glass widget is using.
enum GlassTier {
  /// Apple's real Liquid Glass: `UIGlassEffect` platform view (iOS 26+).
  ///
  /// Blurs (regular) or bends (clear) the Flutter content drawn beneath it,
  /// but can't be faded or masked from Flutter. Prefer [liquid] for the
  /// iridescent droplet with chromatic aberration and magnification.
  native,

  /// Impeller live-backdrop liquid lens (chromatic aberration, jelly
  /// morph, magnification). Works on iOS/Android with Impeller; falls back
  /// to a frosted bar on Skia/Web. Requires stacking the bar over page
  /// content (not a solid Scaffold `bottomNavigationBar` alone).
  liquid,

  /// No native or Impeller glass: surfaces and buttons draw a Flutter
  /// frosted fallback (or a solid fill), nav bars a solid bar, with
  /// identical layout. Used everywhere native glass is unavailable and
  /// liquid is not requested (or as an explicit override).
  plain,
}

/// Capability detection for Liquid Glass rendering tiers.
///
/// - [GlassTier.native] — real `UIGlassEffect` on iOS 26+.
/// - [GlassTier.liquid] — Impeller refraction droplet (any Impeller host).
/// - [GlassTier.plain] — Flutter-drawn fallback.
final class LiquidGlassPlatform {
  LiquidGlassPlatform._();

  /// Whether the OS provides Apple's native Liquid Glass material (iOS 26+),
  /// i.e. a real `UIGlassEffect` platform view is available.
  static bool get supportsNativeGlass {
    if (kIsWeb) return false;
    if (defaultTargetPlatform != TargetPlatform.iOS) return false;
    return osMajorVersion >= firstNativeLiquidGlassIosVersion;
  }

  /// Whether the Impeller liquid-lens path can be requested.
  ///
  /// True on mobile/desktop Flutter hosts (not web). Actual refraction
  /// quality still depends on Impeller being enabled (`FLTEnableImpeller`).
  static bool get supportsLiquidLens {
    if (kIsWeb) return false;
    return true;
  }

  /// Whether navigation can be handed off to a native `UITabBarController`
  /// overlay (iOS 26+, advanced/optional module).
  ///
  /// This is a capability flag only — the shell is never installed
  /// automatically. See `LiquidGlassNativeTabShell`.
  static bool get supportsNativeTabShell => supportsNativeGlass;

  /// Central tier resolution used by every widget in this package (unless
  /// overridden with `forceTier`).
  ///
  /// Default: [GlassTier.native] on iOS 26+, else [GlassTier.plain].
  /// Pass [preferLiquid] to pick the Impeller droplet when available
  /// (recommended for floating nav that must match the rainbow-lens look).
  static GlassTier resolveTier({bool preferLiquid = false}) {
    if (preferLiquid && supportsLiquidLens) return GlassTier.liquid;
    if (supportsNativeGlass) return GlassTier.native;
    return GlassTier.plain;
  }

  /// Parsed host OS major version (debug/diagnostics).
  static int get osMajorVersion => os_version.osMajorVersion();
}
