import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../bottom_nav/bottom_nav_controller.dart';
import '../bottom_nav/impeller_liquid_bottom_nav_bar.dart';
import '../bottom_nav/native_glass_bottom_nav_bar.dart';
import '../bottom_nav/plain_bottom_nav_bar.dart';
import '../models/liquid_glass_nav_item.dart';
import '../platform/liquid_glass_platform.dart';
import '../theme/liquid_glass_style.dart';
import '../theme/liquid_glass_theme.dart';

/// Composable Liquid Glass bottom navigation bar.
///
/// Tiers:
/// - [GlassTier.native] — Apple `UIGlassEffect` capsule (iOS 26+), blurring
///   the page content beneath it.
/// - [GlassTier.liquid] — Impeller iridescent droplet that refracts content
///   behind the bar. Use [LiquidGlassBottomNav.liquid] or
///   `preferLiquid: true`. Must be stacked over page content.
/// - [GlassTier.plain] — solid bar, identical layout.
///
/// For Apple's system `UITabBarController`, see `LiquidGlassNativeTabShell`.
class LiquidGlassBottomNav extends StatelessWidget {
  const LiquidGlassBottomNav({
    required this.items,
    required this.currentIndex,
    required this.onIndexChanged,
    this.theme = LiquidGlassTheme.defaultTheme,
    this.style,
    this.forceTier,
    this.preferLiquid = false,
    this.visibility = true,
    this.chromaticAberration = 0.02,
    this.pillGrowHeight = 20,
    this.hideLabels = false,
    this.showDebugBadge = false,
    super.key,
  });

  /// Forces the Impeller liquid droplet path (rainbow rim + jelly morph).
  ///
  /// Stack over page content:
  /// ```dart
  /// Stack(children: [
  ///   page,
  ///   LiquidGlassBottomNav.liquid(...),
  /// ])
  /// ```
  const LiquidGlassBottomNav.liquid({
    required this.items,
    required this.currentIndex,
    required this.onIndexChanged,
    this.theme = LiquidGlassTheme.defaultTheme,
    this.style,
    this.visibility = true,
    this.chromaticAberration = 0.02,
    this.pillGrowHeight = 20,
    this.hideLabels = true,
    this.showDebugBadge = false,
    super.key,
  })  : forceTier = GlassTier.liquid,
        preferLiquid = true;

  final List<LiquidGlassNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onIndexChanged;
  final LiquidGlassTheme theme;

  /// Overrides the bar's glass material across native/plain tiers when
  /// provided. Ignored by the liquid Impeller tier (which uses its own
  /// tuned lens style).
  final LiquidGlassStyle? style;

  /// Overrides automatic tier selection. Useful for testing/screenshots.
  final GlassTier? forceTier;

  /// When [forceTier] is null, prefer [GlassTier.liquid] over native when
  /// the liquid lens is available.
  final bool preferLiquid;

  /// Animates the bar in/out (liquid tier) or still draws it (native/plain).
  final bool visibility;

  /// Liquid tier only: rainbow rim strength.
  final double chromaticAberration;

  /// Liquid tier only: droplet growth outside the capsule.
  final double pillGrowHeight;

  /// Liquid tier: hide text labels (icon-only). Native/plain still show
  /// labels from [LiquidGlassNavItem.label] unless empty.
  final bool hideLabels;

  /// Debug builds only: overlays a small `nav:<tier> os<version>` badge
  /// above the bar so you can see which tier rendered. No-op in release.
  final bool showDebugBadge;

  /// Body bottom padding so content clears the floating capsule + droplet.
  static double contentBottomClearance(
    BuildContext context, {
    LiquidGlassTheme theme = LiquidGlassTheme.defaultTheme,
    double pillGrowHeight = 20,
  }) {
    return ImpellerLiquidBottomNavBar.contentBottomClearance(
      context,
      theme: theme,
      pillGrowHeight: pillGrowHeight,
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = BottomNavController(
      items: items,
      currentIndex: currentIndex,
      onIndexChange: onIndexChanged,
      activeColor: theme.activeColor,
      inactiveColor: theme.inactiveColor,
    );

    final tier = forceTier ??
        LiquidGlassPlatform.resolveTier(preferLiquid: preferLiquid);

    final Widget bar;
    switch (tier) {
      case GlassTier.liquid:
        bar = ImpellerLiquidBottomNavBar(
          items: items,
          currentIndex: currentIndex,
          onIndexChanged: onIndexChanged,
          theme: theme,
          visibility: visibility,
          chromaticAberration: chromaticAberration,
          pillGrowHeight: pillGrowHeight,
          hideLabels: hideLabels,
        );
      case GlassTier.native:
        bar = visibility
            ? NativeGlassBottomNavBar(
                controller: controller,
                theme: theme,
                style: style,
              )
            : const SizedBox.shrink();
      case GlassTier.plain:
        bar = visibility
            ? PlainBottomNavBar(
                controller: controller,
                theme: theme,
                style: style,
              )
            : const SizedBox.shrink();
    }

    if (!showDebugBadge || !kDebugMode) return bar;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        bar,
        Positioned(
          top: -18,
          left: 0,
          right: 0,
          child: Center(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Text(
                  'nav:${tier.name} os${LiquidGlassPlatform.osMajorVersion}',
                  style: const TextStyle(color: Colors.white, fontSize: 10),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
