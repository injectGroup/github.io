import 'package:flutter/material.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart' as easy;

import '../models/liquid_glass_nav_item.dart';
import '../theme/liquid_glass_theme.dart';

/// Impeller live-backdrop bottom nav: iridescent liquid droplet selection
/// that refracts Flutter content behind the bar.
///
/// Must be stacked **over** page content (last child of a [Stack]). Place
/// it in `Scaffold.bottomNavigationBar` alone and the lens has nothing
/// meaningful to sample.
class ImpellerLiquidBottomNavBar extends StatelessWidget {
  const ImpellerLiquidBottomNavBar({
    required this.items,
    required this.currentIndex,
    required this.onIndexChanged,
    this.theme = LiquidGlassTheme.defaultTheme,
    this.visibility = true,
    this.chromaticAberration = 0.02,
    this.pillGrowHeight = 20,
    this.hideLabels = true,
    super.key,
  });

  final List<LiquidGlassNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onIndexChanged;
  final LiquidGlassTheme theme;
  final bool visibility;

  /// Rainbow rim strength on the selection droplet.
  final double chromaticAberration;

  /// How far the droplet grows above/below the bar capsule.
  final double pillGrowHeight;

  /// When true (default), tabs are icon-only — matches modern liquid nav.
  final bool hideLabels;

  /// Body bottom padding so scroll content clears the floating capsule.
  static double contentBottomClearance(
    BuildContext context, {
    LiquidGlassTheme theme = LiquidGlassTheme.defaultTheme,
    double pillGrowHeight = 20,
  }) {
    return theme.barHeight +
        pillGrowHeight +
        theme.barOuterPaddingTop +
        theme.barOuterPaddingBottom +
        MediaQuery.paddingOf(context).bottom;
  }

  static easy.LiquidGlassShape _barShape(double cornerRadius) {
    return easy.LiquidGlassShape.continuousRoundedRectangle(
      cornerRadius: cornerRadius,
      borderWidth: 0.5,
      lightIntensity: 0.85,
      lightDirection: 90,
      borderType: const easy.OpticalBorder(
        borderSaturation: 1.05,
        ambientIntensity: 0.8,
        borderSolidity: 0.3,
      ),
    );
  }

  static easy.LiquidGlassShape _dropletShape(double cornerRadius) {
    return easy.LiquidGlassShape.squircle(
      cornerRadius: cornerRadius,
      clipQuality: easy.LiquidGlassClipQuality.exact,
      borderWidth: 1.2,
      lightIntensity: 1.4,
      lightDirection: 115,
      borderType: const easy.OpticalBorder(
        borderSaturation: 1.8,
        ambientIntensity: 1.25,
        borderSolidity: 0.5,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final selectedIcon = theme.activeColor;
    final unselectedIcon = theme.inactiveColor;
    final barWidth =
        MediaQuery.sizeOf(context).width - (theme.barHorizontalMargin * 2);

    final barShape = _barShape(theme.liquidBarBorderRadius);
    final dropletShape = _dropletShape(40);
    final white = theme.glassSurfaceColor;

    return easy.LiquidGlassBottomNavBar.withImpeller(
      width: barWidth,
      height: theme.barHeight,
      visibility: visibility,
      margin: EdgeInsets.only(
        left: theme.barHorizontalMargin,
        right: theme.barHorizontalMargin,
        top: theme.barOuterPaddingTop,
        bottom: theme.barOuterPaddingBottom,
      ),
      selectedIndex: currentIndex.clamp(0, items.length - 1),
      onChanged: (int index) {
        items[index].onTap?.call();
        onIndexChanged(index);
      },
      itemStyle: easy.LiquidGlassNavItemStyle(
        selectedColor: selectedIcon,
        unselectedColor: unselectedIcon,
        iconSize: theme.iconSize,
        labelFontSize: hideLabels ? 0 : theme.labelFontSize,
        iconLabelGap: hideLabels ? 0 : theme.iconLabelSpacing,
      ),
      pillStyle: easy.LiquidGlassNavPillStyle(
        mode: easy.LiquidGlassPillMode.both,
        animated: true,
        show: true,
        growHeight: pillGrowHeight,
        shape: dropletShape,
        color: isDark
            ? const Color(0x33FFFFFF)
            : white.withValues(alpha: 0.38),
        glassStyle: easy.LiquidGlassStyle(
          shape: dropletShape,
          appearance: easy.LiquidGlassAppearance(
            color: isDark
                ? const Color(0x1AFFFFFF)
                : white.withValues(alpha: 0.12),
            // Keep the droplet sharp so selected icons stay readable.
            blur: const easy.LiquidGlassBlur(sigmaX: 2, sigmaY: 2),
            saturation: 1.2,
            enableInnerRadiusTransparent: true,
          ),
          refraction: easy.LiquidGlassRefraction(
            distortion: 0.10,
            distortionWidth: 16,
            magnification: 1.05,
            chromaticAberration: chromaticAberration,
          ),
        ),
        rest: easy.LiquidGlassStyle(
          shape: dropletShape,
          appearance: easy.LiquidGlassAppearance(
            color: isDark
                ? const Color(0x22FFFFFF)
                : white.withValues(alpha: 0.22),
            blur: const easy.LiquidGlassBlur(sigmaX: 1.5, sigmaY: 1.5),
          ),
        ),
        travelStiffness: 220,
        travelDamping: 26,
        jelly: const easy.LiquidGlassJellyConfig(
          style: easy.LiquidGlassJellyStyle.squashStretch,
          stiffness: 200,
          damping: 11,
          maxVelocity: 8,
          velocityClamp: 75,
          stretchWidth: 24,
          squashHeight: 14,
          anchorBias: -1.0,
          recoilScale: 3.6,
          recoilAnchor: 1.0,
          directionTau: 0.38,
        ),
        distortion: 0.10,
        distortionWidth: 16,
        magnification: 1.05,
        blur: const easy.LiquidGlassBlur(sigmaX: 2, sigmaY: 2),
      ),
      style: easy.LiquidGlassStyle(
        shape: barShape,
        appearance: easy.LiquidGlassAppearance(
          color: isDark
              ? white.withValues(alpha: 0.14)
              : white.withValues(alpha: 0.55),
          blur: const easy.LiquidGlassBlur(sigmaX: 10, sigmaY: 10),
          saturation: 1.08,
        ),
        refraction: const easy.LiquidGlassRefraction(
          distortion: 0.05,
          distortionWidth: 20,
          chromaticAberration: 0.006,
        ),
      ),
      items: items.map(_mapItem).toList(),
    );
  }

  easy.LiquidGlassTabBarItem _mapItem(LiquidGlassNavItem item) {
    final label = hideLabels || item.label.isEmpty ? null : item.label;
    return easy.LiquidGlassTabBarItem.custom(
      label: label,
      iconBuilder: (BuildContext context, easy.LiquidGlassGlyph g) {
        final glyph = LiquidGlassNavGlyph(
          color: g.color,
          size: g.size,
          selected: g.selected,
        );
        final builder = item.iconBuilder;
        if (builder != null) {
          return builder(context, glyph);
        }
        return ColorFiltered(
          colorFilter: ColorFilter.mode(g.color, BlendMode.srcIn),
          child: SizedBox(
            width: g.size,
            height: g.size,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: g.selected ? (item.activeIcon ?? item.icon) : item.icon,
            ),
          ),
        );
      },
    );
  }
}
