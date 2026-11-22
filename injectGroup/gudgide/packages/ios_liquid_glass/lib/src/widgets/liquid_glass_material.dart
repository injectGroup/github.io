import 'package:flutter/material.dart';

import '../theme/liquid_glass_style.dart';
import 'liquid_glass_container.dart';

/// Drop-in glass **material** for an existing UI tree.
///
/// Does not invent icons, labels, or selection chrome — only paints glass
/// behind [child]. Prefer this over replacing your bar with
/// [LiquidGlassBottomNav] / the native tab shell when you must keep the
/// current design.
///
/// ```dart
/// LiquidGlassMaterial(
///   borderRadius: 70,
///   style: LiquidGlassStyle(
///     nativeVariant: NativeGlassVariant.clear,
///     plainColor: myBarTint,
///   ),
///   child: myExistingNavRow,
/// )
/// ```
class LiquidGlassMaterial extends StatelessWidget {
  const LiquidGlassMaterial({
    required this.child,
    this.borderRadius = 32,
    this.padding,
    this.margin,
    this.width,
    this.height,
    this.style = LiquidGlassStyle.defaultStyle,
    this.decoration,
    super.key,
  });

  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double? width;
  final double? height;
  final LiquidGlassStyle style;

  /// Optional outer decoration (e.g. drop shadow / rim) drawn **around**
  /// the glass — does not replace the glass fill.
  final BoxDecoration? decoration;

  @override
  Widget build(BuildContext context) {
    Widget glass = LiquidGlassContainer(
      borderRadius: borderRadius,
      padding: padding,
      width: width,
      height: height,
      style: style,
      child: child,
    );

    if (decoration != null) {
      glass = DecoratedBox(
        decoration: decoration!.copyWith(
          // Glass owns the fill; keep only border / shadow from caller.
          color: null,
          gradient: null,
          borderRadius: BorderRadius.circular(borderRadius),
        ),
        child: glass,
      );
    }

    if (margin != null) {
      glass = Padding(padding: margin!, child: glass);
    }

    return glass;
  }
}
