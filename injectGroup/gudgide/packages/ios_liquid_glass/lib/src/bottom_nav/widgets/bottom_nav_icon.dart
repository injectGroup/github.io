import 'package:flutter/material.dart';

import '../../models/liquid_glass_nav_item.dart';
import '../../theme/liquid_glass_theme.dart';

class BottomNavIcon extends StatelessWidget {
  const BottomNavIcon({
    required this.item,
    required this.color,
    required this.isActive,
    this.theme = LiquidGlassTheme.defaultTheme,
    super.key,
  });

  final LiquidGlassNavItem item;
  final Color color;
  final bool isActive;
  final LiquidGlassTheme theme;

  @override
  Widget build(BuildContext context) {
    final builder = item.iconBuilder;
    if (builder != null) {
      return builder(
        context,
        LiquidGlassNavGlyph(
          color: color,
          size: theme.iconSize,
          selected: isActive,
        ),
      );
    }

    final icon = isActive ? (item.activeIcon ?? item.icon) : item.icon;
    return IconTheme.merge(
      data: IconThemeData(color: color, size: theme.iconSize),
      child: icon,
    );
  }
}
