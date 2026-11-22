import 'package:flutter/material.dart';

import '../models/liquid_glass_nav_item.dart';

/// Shared state passed to each bottom-nav bar implementation.
class BottomNavController {
  const BottomNavController({
    required this.items,
    required this.currentIndex,
    required this.onIndexChange,
    required this.activeColor,
    required this.inactiveColor,
  }) : assert(items.length >= 2, 'Provide at least two items');

  final List<LiquidGlassNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onIndexChange;
  final Color activeColor;
  final Color inactiveColor;

  void onItemTap(int index) {
    items[index].onTap?.call();
    onIndexChange(index);
  }

  bool isActive(int index) => index == currentIndex;
}
