import 'package:flutter/material.dart';

import '../theme/liquid_glass_style.dart';
import '../theme/liquid_glass_theme.dart';
import '../widgets/liquid_glass_surface.dart';
import 'bottom_nav_controller.dart';
import 'widgets/bottom_nav_active_indicator.dart';
import 'widgets/bottom_nav_glass_border.dart';
import 'widgets/bottom_nav_items_row.dart';
import 'widgets/bottom_nav_shell.dart';

/// Bottom bar backed by Apple's native Liquid Glass material (iOS 26+).
///
/// Layout mirrors the plain bar: a fixed-height capsule. The glass surface
/// is a [LiquidGlassSurface] platform view, with items and the sliding
/// indicator drawn as Flutter widgets on top.
///
/// Height is capped to [LiquidGlassTheme.barHeight] so this widget does not
/// expand when placed in a parent [Stack] (platform views would otherwise
/// fill the screen with blur).
class NativeGlassBottomNavBar extends StatelessWidget {
  const NativeGlassBottomNavBar({
    required this.controller,
    this.theme = LiquidGlassTheme.defaultTheme,
    this.style,
    super.key,
  });

  final BottomNavController controller;
  final LiquidGlassTheme theme;

  /// Configures the native `UIGlassEffect` surface (variant, interactivity,
  /// tint) when provided.
  final LiquidGlassStyle? style;

  @override
  Widget build(BuildContext context) {
    return BottomNavShell(
      theme: theme,
      child: SizedBox(
        height: theme.barHeight,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(
                    theme.liquidBarBorderRadius,
                  ),
                  boxShadow: theme.barDropShadows,
                ),
              ),
            ),
            // UIKit rounds the native glass itself. A Flutter clip around
            // it would mask the view's parent, which UIKit doesn't support.
            Positioned.fill(
              child: LiquidGlassSurface(
                borderRadius: theme.liquidBarBorderRadius,
                style: style ?? LiquidGlassStyle.defaultStyle,
              ),
            ),
            ClipRRect(
              borderRadius: BorderRadius.circular(theme.liquidBarBorderRadius),
              child: Padding(
                padding: theme.liquidBarInnerPadding,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final itemWidth =
                        constraints.maxWidth / controller.items.length;

                    return SizedBox(
                      height: theme.liquidBarContentHeight,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          BottomNavActiveIndicator(
                            currentIndex: controller.currentIndex,
                            itemCount: controller.items.length,
                            itemWidth: itemWidth,
                            activeColor: controller.activeColor,
                            theme: theme,
                          ),
                          BottomNavItemsRow(
                            controller: controller,
                            theme: theme,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
            Positioned.fill(child: BottomNavGlassBorder(theme: theme)),
          ],
        ),
      ),
    );
  }
}
