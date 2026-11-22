import 'package:flutter/material.dart';

import '../../theme/liquid_glass_theme.dart';

/// Outer safe-area padding shared by all bottom-nav bar variants.
class BottomNavShell extends StatelessWidget {
  const BottomNavShell({
    required this.child,
    this.theme = LiquidGlassTheme.defaultTheme,
    super.key,
  });

  final Widget child;
  final LiquidGlassTheme theme;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(padding: theme.barOuterPadding, child: child),
    );
  }
}
