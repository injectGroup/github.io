import 'package:flutter/widgets.dart';

import '../models/liquid_glass_native_tab.dart';
import '../models/liquid_glass_nav_item.dart';

@immutable
class LiquidGlassTabDestination {
  const LiquidGlassTabDestination({
    required this.title,
    required this.page,
    this.systemImage,
    this.selectedSystemImage,
    this.icon,
    this.selectedIcon,
    this.fallbackItem,
    this.badge,
  }) : assert(
          fallbackItem != null || icon != null,
          'Provide fallbackItem or icon for non-iOS fallback',
        );

  final String title;
  final Widget page;
  final String? systemImage;
  final String? selectedSystemImage;
  final Widget? icon;
  final Widget? selectedIcon;
  final LiquidGlassNavItem? fallbackItem;
  final String? badge;

  LiquidGlassNativeTab toNativeTab() {
    return LiquidGlassNativeTab(
      title: title,
      systemImage: systemImage ?? 'circle',
      selectedSystemImage: selectedSystemImage ?? systemImage ?? 'circle.fill',
      badge: badge,
    );
  }

  LiquidGlassNavItem toFallbackItem() {
    if (fallbackItem != null) return fallbackItem!;
    return LiquidGlassNavItem(
      label: title,
      icon: icon!,
      activeIcon: selectedIcon,
    );
  }
}
