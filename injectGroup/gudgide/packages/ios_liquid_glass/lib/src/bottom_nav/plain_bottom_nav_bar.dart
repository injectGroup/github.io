import 'package:flutter/material.dart';

import '../theme/liquid_glass_style.dart';
import '../theme/liquid_glass_theme.dart';
import 'bottom_nav_controller.dart';
import 'widgets/bottom_nav_items_row.dart';
import 'widgets/bottom_nav_shell.dart';

/// Solid bar with no glass effect — the Android default, and the fallback
/// wherever no effect is wanted. Layout matches [FrostedBottomNavBar]
/// exactly; only the material differs (opaque fill, no blur).
class PlainBottomNavBar extends StatelessWidget {
  const PlainBottomNavBar({
    required this.controller,
    this.theme = LiquidGlassTheme.defaultTheme,
    this.style,
    super.key,
  });

  final BottomNavController controller;
  final LiquidGlassTheme theme;

  /// Overrides the bar's surface color/border when provided.
  final LiquidGlassStyle? style;

  @override
  Widget build(BuildContext context) {
    final fill =
        style?.plainColor ?? Theme.of(context).colorScheme.surface;
    final borderWidth = theme.barBorderWidth;

    return BottomNavShell(
      theme: theme,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(theme.borderRadius),
          border: borderWidth > 0
              ? Border.all(
                  color: theme.inactiveColor.withValues(alpha: 0.25),
                  width: borderWidth,
                )
              : null,
          boxShadow: theme.barDropShadows,
        ),
        child: SizedBox(
          height: theme.barHeight,
          child: Padding(
            padding: EdgeInsets.all(theme.barInnerPadding),
            child: BottomNavItemsRow(controller: controller, theme: theme),
          ),
        ),
      ),
    );
  }
}
