import 'package:flutter/material.dart';
import 'package:ios_liquid_glass/ios_liquid_glass.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart' as easy;

/// Impeller liquid bottom nav with a **persistent** refractive selection lens.
///
/// Optics follow Apple Liquid Glass / thick-lens guidance: bend light at the
/// rim (Snell's-law edge band), keep the icon center readable, and avoid
/// rainbow chromatic wash. See:
/// https://developer.apple.com/documentation/swiftui/applying-liquid-glass-to-custom-views
class GudgideLiquidBottomNav extends StatelessWidget {
  const GudgideLiquidBottomNav({
    required this.items,
    required this.currentIndex,
    required this.onIndexChanged,
    required this.theme,
    this.visibility = true,
    this.pillGrowHeight = 10,
    this.hideLabels = false,
    /// Subtle whole-surface thick-glass zoom (`1` = none). Apple lensing is
    /// mild — not a loupe (Glasskit default zoom ≈ 0.15 → ~1.04–1.06).
    this.magnification = 1.04,
    /// Glass refractive index for the optical rim (~1.5 = real glass).
    this.refractionIndex = 1.5,
    /// Narrow rim band so bend stays at the edge (LiquidLens-style).
    this.refractionWidth = 12,
    /// Displacement strength inside that rim only (`0`–`1`).
    this.opticalDepth = 0.14,
    /// Near-zero fringe — package defaults use `0.002`; higher values look
    /// like neon rainbow, not Liquid Glass.
    this.chromaticAberration = 0.0015,
    super.key,
  });

  final List<LiquidGlassNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onIndexChanged;
  final LiquidGlassTheme theme;
  final bool visibility;
  final double pillGrowHeight;
  final bool hideLabels;
  final double magnification;
  final double refractionIndex;
  final double refractionWidth;
  final double opticalDepth;
  final double chromaticAberration;

  /// Body bottom padding so content clears the floating capsule + droplet.
  static double contentBottomClearance(
    BuildContext context, {
    required LiquidGlassTheme theme,
    double pillGrowHeight = 10,
  }) {
    return theme.barHeight +
        pillGrowHeight +
        theme.barOuterPaddingTop +
        theme.barOuterPaddingBottom +
        MediaQuery.paddingOf(context).bottom;
  }

  /// Optical rim bend — shape-following edge refraction, not radial mush.
  easy.LiquidGlassRefraction get _pillRefraction => easy.LiquidGlassRefraction(
        magnification: magnification,
        chromaticAberration: chromaticAberration,
        refractionMode: easy.LiquidGlassRefractionMode.shapeRefraction,
        refractionType: easy.OpticalRefraction(
          refraction: refractionIndex,
          refractionWidth: refractionWidth,
          depth: opticalDepth,
        ),
      );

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
      borderWidth: 1.0,
      lightIntensity: 1.15,
      lightDirection: 100,
      borderType: const easy.OpticalBorder(
        borderSaturation: 1.15,
        ambientIntensity: 1.0,
        borderSolidity: 0.35,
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
    final pillRefraction = _pillRefraction;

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
            ? const Color(0x28FFFFFF)
            : white.withValues(alpha: 0.28),
        glassStyle: easy.LiquidGlassStyle(
          shape: dropletShape,
          appearance: easy.LiquidGlassAppearance(
            color: isDark
                ? const Color(0x14FFFFFF)
                : white.withValues(alpha: 0.10),
            // Keep center sharp — Liquid Glass is rim bend, not blur mush.
            blur: const easy.LiquidGlassBlur(sigmaX: 0.6, sigmaY: 0.6),
            saturation: 1.04,
            enableInnerRadiusTransparent: true,
          ),
          refraction: pillRefraction,
        ),
        rest: easy.LiquidGlassStyle(
          shape: dropletShape,
          appearance: easy.LiquidGlassAppearance(
            color: isDark
                ? const Color(0x44FFFFFF)
                : white.withValues(alpha: 0.45),
            blur: const easy.LiquidGlassBlur(sigmaX: 1.0, sigmaY: 1.0),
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
          stretchWidth: 20,
          squashHeight: 10,
          anchorBias: -1.0,
          recoilScale: 3.0,
          recoilAnchor: 1.0,
          directionTau: 0.38,
        ),
        // Legacy flat knobs (used when glassStyle.refraction is null).
        distortion: opticalDepth,
        distortionWidth: refractionWidth,
        magnification: magnification,
        blur: const easy.LiquidGlassBlur(sigmaX: 0.6, sigmaY: 0.6),
      ),
      style: easy.LiquidGlassStyle(
        shape: barShape,
        appearance: easy.LiquidGlassAppearance(
          color: isDark
              ? white.withValues(alpha: 0.14)
              : white.withValues(alpha: 0.55),
          blur: const easy.LiquidGlassBlur(sigmaX: 10, sigmaY: 10),
          saturation: 1.05,
        ),
        refraction: easy.LiquidGlassRefraction(
          magnification: 1.02,
          chromaticAberration: 0.001,
          refractionMode: easy.LiquidGlassRefractionMode.shapeRefraction,
          refractionType: const easy.OpticalRefraction(
            refraction: 1.2,
            refractionWidth: 14,
            depth: 0.05,
          ),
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
