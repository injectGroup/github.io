import 'package:flutter/material.dart';

import '../theme/liquid_glass_style.dart';
import 'adaptive_glass_surface.dart';

/// The general-purpose Liquid Glass widget: clip + glass + padding around
/// any child. Not tied to navigation — use it for cards, panels, sheets,
/// anywhere you want an Apple-style glass background.
///
/// Works like a [Container] with a glass background: [width], [height],
/// [constraints], [margin], and [alignment] behave the same way, and
/// [style] restyles the glass across all rendering tiers. An optional
/// [onTap] makes the whole surface tappable.
class LiquidGlassContainer extends StatelessWidget {
  const LiquidGlassContainer({
    required this.child,
    this.borderRadius = 32,
    this.padding,
    this.margin,
    this.width,
    this.height,
    this.constraints,
    this.alignment,
    this.style = LiquidGlassStyle.defaultStyle,
    this.onTap,
    this.forceTier,
    super.key,
  });

  final Widget child;
  final double borderRadius;

  /// Padding between the glass edge and [child].
  final EdgeInsetsGeometry? padding;

  /// Space around the outside of the glass surface.
  final EdgeInsetsGeometry? margin;

  /// Fixed width of the glass surface (margin excluded).
  final double? width;

  /// Fixed height of the glass surface (margin excluded).
  final double? height;

  /// Additional layout constraints, combined with [width]/[height] the same
  /// way [Container] combines them.
  final BoxConstraints? constraints;

  /// How to align [child] within the glass surface.
  final AlignmentGeometry? alignment;

  /// Cross-tier appearance configuration.
  final LiquidGlassStyle style;

  /// Makes the whole glass surface tappable when provided.
  final VoidCallback? onTap;

  final GlassTier? forceTier;

  @override
  Widget build(BuildContext context) {
    Widget content = child;
    if (alignment != null) {
      content = Align(alignment: alignment!, child: content);
    }
    if (padding != null) {
      content = Padding(padding: padding!, child: content);
    }

    Widget result = AdaptiveGlassSurface(
      borderRadius: borderRadius,
      style: style,
      forceTier: forceTier,
      child: content,
    );

    // Unconditional, so toggling onTap never re-inflates (and so recreates)
    // the native glass view below.
    result = GestureDetector(
      onTap: onTap,
      behavior: onTap == null
          ? HitTestBehavior.deferToChild
          : HitTestBehavior.opaque,
      child: result,
    );

    final resolvedConstraints = (width != null || height != null)
        ? constraints?.tighten(width: width, height: height) ??
              BoxConstraints.tightFor(width: width, height: height)
        : constraints;
    if (resolvedConstraints != null) {
      result = ConstrainedBox(constraints: resolvedConstraints, child: result);
    }

    if (margin != null) {
      result = Padding(padding: margin!, child: result);
    }

    return result;
  }
}
