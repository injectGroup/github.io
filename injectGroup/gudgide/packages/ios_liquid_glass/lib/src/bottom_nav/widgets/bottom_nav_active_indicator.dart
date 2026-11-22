import 'package:flutter/material.dart';

import '../../theme/liquid_glass_theme.dart';

/// Sliding pill behind the selected tab (liquid-glass and native bars only).
class BottomNavActiveIndicator extends StatelessWidget {
  const BottomNavActiveIndicator({
    required this.currentIndex,
    required this.itemCount,
    required this.itemWidth,
    required this.activeColor,
    this.theme = LiquidGlassTheme.defaultTheme,
    super.key,
  });

  final int currentIndex;
  final int itemCount;
  final double itemWidth;
  final Color activeColor;
  final LiquidGlassTheme theme;

  @override
  Widget build(BuildContext context) {
    return AnimatedAlign(
      duration: theme.liquidBarAnimationDuration,
      curve: theme.liquidBarAnimationCurve,
      alignment: Alignment(theme.tabAlignment(currentIndex, itemCount), 0),
      child: Container(
        width: itemWidth - theme.activeIndicatorHorizontalInset * 2,
        height: theme.activeIndicatorHeight,
        decoration: theme.activeIndicatorDecoration(activeColor),
      ),
    );
  }
}
