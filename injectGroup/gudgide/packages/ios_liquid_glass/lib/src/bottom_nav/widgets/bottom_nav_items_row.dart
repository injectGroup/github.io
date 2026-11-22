import 'package:flutter/material.dart';

import '../../theme/liquid_glass_theme.dart';
import '../bottom_nav_controller.dart';
import 'bottom_nav_item_tile.dart';

/// Evenly-spaced row of bottom-nav destinations.
class BottomNavItemsRow extends StatelessWidget {
  const BottomNavItemsRow({
    required this.controller,
    this.theme = LiquidGlassTheme.defaultTheme,
    super.key,
  });

  final BottomNavController controller;
  final LiquidGlassTheme theme;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(controller.items.length, (index) {
        return Expanded(
          child: BottomNavItemTile(
            item: controller.items[index],
            isActive: controller.isActive(index),
            activeColor: controller.activeColor,
            inactiveColor: controller.inactiveColor,
            onTap: () => controller.onItemTap(index),
            theme: theme,
          ),
        );
      }),
    );
  }
}
