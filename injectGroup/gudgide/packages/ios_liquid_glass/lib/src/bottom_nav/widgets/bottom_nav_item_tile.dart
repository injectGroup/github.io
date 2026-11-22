import 'package:flutter/material.dart';

import '../../models/liquid_glass_nav_item.dart';
import '../../theme/liquid_glass_theme.dart';
import 'bottom_nav_icon.dart';

class BottomNavItemTile extends StatelessWidget {
  const BottomNavItemTile({
    required this.item,
    required this.isActive,
    required this.activeColor,
    required this.inactiveColor,
    required this.onTap,
    this.theme = LiquidGlassTheme.defaultTheme,
    super.key,
  });

  final LiquidGlassNavItem item;
  final bool isActive;
  final Color activeColor;
  final Color inactiveColor;
  final VoidCallback onTap;
  final LiquidGlassTheme theme;

  @override
  Widget build(BuildContext context) {
    final color = isActive ? activeColor : inactiveColor;

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Center(
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: isActive
                ? theme.itemPaddingHorizontalActive
                : theme.itemPaddingHorizontalInactive,
            vertical: theme.itemPaddingVertical,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              BottomNavIcon(
                item: item,
                color: color,
                isActive: isActive,
                theme: theme,
              ),
              if (item.label.isNotEmpty) ...[
                SizedBox(height: theme.iconLabelSpacing),
                AnimatedDefaultTextStyle(
                  duration: theme.labelAnimationDuration,
                  style: TextStyle(
                    color: color,
                    fontWeight: isActive
                        ? theme.activeLabelWeight
                        : theme.inactiveLabelWeight,
                    fontSize: theme.labelFontSize,
                  ),
                  child: Text(
                    item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
