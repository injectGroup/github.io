import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:ios_liquid_glass/ios_liquid_glass.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart' as easy;

/// Impeller liquid bottom nav with a **persistent** refractive selection lens.
///
/// Icons stay in the lens capture so liquid morph reads, and a sharp
/// [OverlayPortal] copy sits above Impeller. Use [magnification] `1.0` so
/// the capture does not stick out past the sharp overlay.
///
/// On Flutter web / Skia (`ImageFilter.isShaderFilterSupported == false`),
/// Impeller refraction is unavailable — [withImpeller] would fall back to a
/// flat tint that blends into the bar. This widget instead paints a tall
/// frosted [BackdropFilter] selection capsule so the active tab still reads
/// like the iOS glass droplet.
class GudgideLiquidBottomNav extends StatelessWidget {
  const GudgideLiquidBottomNav({
    required this.items,
    required this.currentIndex,
    required this.onIndexChanged,
    required this.theme,
    this.visibility = true,
    this.chromaticAberration = 0,
    // Why: large grow turns end-tab selection into a second oval past the
    // stadium rim (most visible on Admin). Keep a mild lift only.
    this.pillGrowHeight = 10,
    this.hideLabels = false,
    /// Must stay `1.0` with the sharp Overlay — higher zoom peeks past it.
    this.magnification = 1.0,
    this.distortion = 0.12,
    this.distortionWidth = 18,
    super.key,
  });

  final List<LiquidGlassNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onIndexChanged;
  final LiquidGlassTheme theme;
  final bool visibility;
  final double chromaticAberration;
  final double pillGrowHeight;
  final bool hideLabels;
  final double magnification;
  final double distortion;
  final double distortionWidth;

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

  /// Stadium / oval capsule for the long bar (radius ≈ half the short side).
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

  /// Apple-style selection capsule. Radius tracks half the short side so the
  /// pill stays a stadium as it grows — never a fixed squircle that reads as
  /// a circle when tab cells are narrow (6 destinations including Admin).
  static easy.LiquidGlassShape _selectionCapsule(double shortSide) {
    return easy.LiquidGlassShape.continuousRoundedRectangle(
      cornerRadius: shortSide / 2,
      borderWidth: 1.0,
      lightIntensity: 1.3,
      lightDirection: 80,
      borderType: const easy.OpticalBorder(
        borderSaturation: 1.4,
        ambientIntensity: 1.0,
        borderSolidity: 0.5,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Why: web reports isShaderFilterSupported == false; Impeller morph is a
    // no-op and the package plain-bar fill matches the bar tint → invisible.
    if (!ui.ImageFilter.isShaderFilterSupported) {
      return _WebFrostedBottomNav(
        items: items,
        currentIndex: currentIndex,
        onIndexChanged: onIndexChanged,
        theme: theme,
        visibility: visibility,
        pillGrowHeight: pillGrowHeight,
        hideLabels: hideLabels,
      );
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final selectedIcon = theme.activeColor;
    final unselectedIcon = theme.inactiveColor;
    final barWidth =
        MediaQuery.sizeOf(context).width - (theme.barHorizontalMargin * 2);

    // Why: radius = half bar height → true stadium oval (iOS dock), not a
    // softer continuous corner that reads as a flat rounded rect.
    final stadiumRadius = theme.barHeight / 2;
    final barShape = _barShape(
      math.max(theme.liquidBarBorderRadius, stadiumRadius),
    );
    // Approximate selection short side from bar content + mild grow so the
    // capsule corners stay stadium-shaped (package also height-tracks).
    final selectionShortSide =
        (theme.liquidBarContentHeight + pillGrowHeight).clamp(40.0, 72.0);
    final selectionShape = _selectionCapsule(selectionShortSide);
    final white = theme.glassSurfaceColor;

    return easy.LiquidGlassBottomNavBar.withImpeller(
      width: barWidth,
      height: theme.barHeight,
      visibility: visibility,
      // Why: bottomCenter + equal side margins keeps the capsule horizontally
      // centered as one floating oval, matching iOS system tab chrome.
      alignment: Alignment.bottomCenter,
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
        shape: selectionShape,
        color: isDark
            ? const Color(0x33FFFFFF)
            : white.withValues(alpha: 0.38),
        glassStyle: easy.LiquidGlassStyle(
          shape: selectionShape,
          appearance: easy.LiquidGlassAppearance(
            color: isDark
                ? const Color(0x1AFFFFFF)
                : white.withValues(alpha: 0.12),
            blur: const easy.LiquidGlassBlur(sigmaX: 2, sigmaY: 2),
            saturation: 1.25,
            enableInnerRadiusTransparent: true,
          ),
          refraction: easy.LiquidGlassRefraction(
            distortion: distortion,
            distortionWidth: distortionWidth,
            magnification: magnification,
            chromaticAberration: chromaticAberration,
          ),
        ),
        // Rest style unused while glass stays mounted; keep a strong fill
        // as fallback if a future package rebuild re-enables cross-fade.
        rest: easy.LiquidGlassStyle(
          shape: selectionShape,
          appearance: easy.LiquidGlassAppearance(
            color: isDark
                ? const Color(0x44FFFFFF)
                : white.withValues(alpha: 0.55),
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
        distortion: distortion,
        distortionWidth: distortionWidth,
        magnification: magnification,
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
        refraction: easy.LiquidGlassRefraction(
          distortion: 0.05,
          distortionWidth: 20,
          chromaticAberration: chromaticAberration * 0.3,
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

/// Web / Skia menubar: frosted bar + tall frosted selection capsule.
///
/// Matches the Impeller overlay layout (full-screen [Stack], bar at bottom)
/// so [AppShell] clearance and coach-tour holes stay valid.
class _WebFrostedBottomNav extends StatelessWidget {
  const _WebFrostedBottomNav({
    required this.items,
    required this.currentIndex,
    required this.onIndexChanged,
    required this.theme,
    required this.visibility,
    required this.pillGrowHeight,
    required this.hideLabels,
  });

  final List<LiquidGlassNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onIndexChanged;
  final LiquidGlassTheme theme;
  final bool visibility;
  final double pillGrowHeight;
  final bool hideLabels;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final white = theme.glassSurfaceColor;
    final safeIndex = currentIndex.clamp(0, items.length - 1);
    final barWidth =
        MediaQuery.sizeOf(context).width - (theme.barHorizontalMargin * 2);
    final totalHeight = theme.barHeight + pillGrowHeight;
    final stadiumRadius = theme.barHeight / 2;
    final barShape = GudgideLiquidBottomNav._barShape(
      math.max(theme.liquidBarBorderRadius, stadiumRadius),
    );

    return IgnorePointer(
      ignoring: !visibility,
      child: AnimatedOpacity(
        opacity: visibility ? 1 : 0,
        duration: theme.liquidBarAnimationDuration,
        curve: theme.liquidBarAnimationCurve,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              left: theme.barHorizontalMargin,
              right: theme.barHorizontalMargin,
              bottom: theme.barOuterPaddingBottom,
              height: totalHeight,
              child: SizedBox(
                width: barWidth,
                height: totalHeight,
                child: Stack(
                  // Why: bottom-align the stadium bar; centering floated the
                  // capsule in the grow band and made the dock read off-oval.
                  alignment: Alignment.bottomCenter,
                  clipBehavior: Clip.none,
                  children: [
                    // Frosted bar capsule (same lens fallback as Impeller path).
                    SizedBox(
                      width: barWidth,
                      height: theme.barHeight,
                      child: easy.LiquidGlassLens(
                        style: easy.LiquidGlassStyle(
                          shape: barShape,
                          appearance: easy.LiquidGlassAppearance(
                            color: isDark
                                ? white.withValues(alpha: 0.14)
                                : white.withValues(alpha: 0.55),
                            blur: const easy.LiquidGlassBlur(
                              sigmaX: 10,
                              sigmaY: 10,
                            ),
                            saturation: 1.08,
                          ),
                        ),
                        child: const SizedBox.expand(),
                      ),
                    ),
                    // Selection capsule + icons — sit on the bar band.
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: theme.barHeight,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final cellWidth =
                                constraints.maxWidth / items.length;
                            // Why: stay inside the bar height so end tabs
                            // (Chat / Admin) do not paint a second oval past
                            // the stadium rim. Width hugs the tab cell —
                            // portrait 0.78×height clamps made a centered disk.
                            final pillHeight = math.min(
                              theme.barHeight - 8,
                              theme.liquidBarContentHeight +
                                  pillGrowHeight * 0.35,
                            ).clamp(40.0, theme.barHeight - 6);
                            final pillWidth = math
                                .min(cellWidth - 10, theme.iconSize + 28)
                                .clamp(40.0, cellWidth - 6);
                            // Full stadium corners (half short side).
                            final cornerRadius =
                                math.min(pillWidth, pillHeight) / 2;

                            return Stack(
                              alignment: Alignment.center,
                              children: [
                                AnimatedAlign(
                                  duration: theme.liquidBarAnimationDuration,
                                  curve: theme.liquidBarAnimationCurve,
                                  alignment: Alignment(
                                    theme.tabAlignment(
                                      safeIndex,
                                      items.length,
                                    ),
                                    0,
                                  ),
                                  child: _FrostedSelectionPill(
                                    width: pillWidth,
                                    height: pillHeight,
                                    cornerRadius: cornerRadius,
                                    theme: theme,
                                    brightness: brightness,
                                  ),
                                ),
                                Row(
                                  children: [
                                    for (var i = 0; i < items.length; i++)
                                      Expanded(
                                        child: _WebNavTab(
                                          item: items[i],
                                          selected: i == safeIndex,
                                          theme: theme,
                                          hideLabel: hideLabels,
                                          onTap: () {
                                            items[i].onTap?.call();
                                            onIndexChanged(i);
                                          },
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tall frosted capsule behind the active tab (web stand-in for Impeller
/// refractive droplet).
class _FrostedSelectionPill extends StatelessWidget {
  const _FrostedSelectionPill({
    required this.width,
    required this.height,
    required this.cornerRadius,
    required this.theme,
    required this.brightness,
  });

  final double width;
  final double height;
  final double cornerRadius;
  final LiquidGlassTheme theme;
  final Brightness brightness;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(cornerRadius);
    final tint = theme.fallbackTint(brightness);
    final border = theme.fallbackBorder(brightness);
    final highlight = theme.fallbackHighlight(brightness);
    final borderWidth =
        theme.liquidIndicatorBorderWidth.clamp(1.0, 2.0);

    // Why: clip only the blur/tint; soft lift shadow sits outside the clip
    // so the selected capsule reads lifted like the Impeller droplet.
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          // Why: keep the lift subtle — a large radial glow turns the
          // rounded-rect silhouette into a soft circle.
          boxShadow: [
            BoxShadow(
              color: theme.shadowColor.withValues(alpha: 0.10),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: SizedBox(
          width: width,
          height: height,
          child: ClipRRect(
            borderRadius: radius,
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
              child: ColoredBox(
                color: tint.withValues(
                  alpha: (tint.a * 1.15).clamp(0.28, 0.62),
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: radius,
                    border: Border.all(color: border, width: borderWidth),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        highlight,
                        highlight.withValues(alpha: 0),
                      ],
                      stops: const [0, 0.5],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WebNavTab extends StatelessWidget {
  const _WebNavTab({
    required this.item,
    required this.selected,
    required this.theme,
    required this.hideLabel,
    required this.onTap,
  });

  final LiquidGlassNavItem item;
  final bool selected;
  final LiquidGlassTheme theme;
  final bool hideLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? theme.activeColor : theme.inactiveColor;
    final glyph = LiquidGlassNavGlyph(
      color: color,
      size: theme.iconSize,
      selected: selected,
    );
    final builder = item.iconBuilder;
    final icon = builder != null
        ? builder(context, glyph)
        : ColorFiltered(
            colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
            child: SizedBox(
              width: theme.iconSize,
              height: theme.iconSize,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: selected ? (item.activeIcon ?? item.icon) : item.icon,
              ),
            ),
          );

    final showLabel = !hideLabel && item.label.isNotEmpty;

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(theme.activeIndicatorBorderRadius),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            icon,
            if (showLabel) ...[
              SizedBox(height: theme.iconLabelSpacing),
              Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: color,
                  fontSize: theme.labelFontSize,
                  fontWeight: selected
                      ? theme.activeLabelWeight
                      : theme.inactiveLabelWeight,
                  fontFamily: theme.labelFontFamily,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
