import 'package:flutter/material.dart';

import '../../theme/liquid_glass_theme.dart';

/// Non-interactive glass border drawn above the liquid-glass surface.
class BottomNavGlassBorder extends StatelessWidget {
  const BottomNavGlassBorder({
    this.theme = LiquidGlassTheme.defaultTheme,
    super.key,
  });

  final LiquidGlassTheme theme;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(theme.liquidBarBorderRadius),
          border: Border.all(
            color: theme.glassSurfaceColor.withValues(
              alpha: theme.glassOverlayBorderOpacity,
            ),
            width: theme.barBorderWidth,
          ),
        ),
      ),
    );
  }
}
