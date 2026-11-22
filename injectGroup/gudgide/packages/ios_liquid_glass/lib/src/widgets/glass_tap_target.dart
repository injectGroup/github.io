import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Expands [child]'s hit area to at least [minSize], centered, without
/// changing layout. Taps in the extra margin are delivered to the nearest
/// point inside [child].
///
/// Hit testing only reaches this widget where every ancestor also covers
/// the point, so it must be the outermost wrapper of the control, and the
/// row or bar holding it should be at least [minSize] tall.
class GlassTapTarget extends SingleChildRenderObjectWidget {
  const GlassTapTarget({
    required this.minSize,
    required super.child,
    super.key,
  });

  /// Minimum hit area. Use 0 on an axis where neighbors sit flush, so an
  /// expanded margin can't steal taps from them.
  final Size minSize;

  @override
  RenderGlassTapTarget createRenderObject(BuildContext context) =>
      RenderGlassTapTarget(minSize);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderGlassTapTarget renderObject,
  ) {
    renderObject.minSize = minSize;
  }
}

class RenderGlassTapTarget extends RenderProxyBox {
  RenderGlassTapTarget(this.minSize);

  Size minSize;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (super.hitTest(result, position: position)) return true;
    final child = this.child;
    if (child == null) return false;

    final dx = math.max(0.0, (minSize.width - size.width) / 2);
    final dy = math.max(0.0, (minSize.height - size.height) / 2);
    if (dx == 0 && dy == 0) return false;
    final area = Rect.fromLTRB(-dx, -dy, size.width + dx, size.height + dy);
    if (!area.contains(position)) return false;

    // Keep the coordinate along any axis that is already in bounds, so a
    // row of actions still resolves the one under the finger.
    final target = Offset(
      math.min(math.max(position.dx, 0), math.max(0, size.width - _inset)),
      math.min(math.max(position.dy, 0), math.max(0, size.height - _inset)),
    );
    return result.addWithRawTransform(
      transform: MatrixUtils.forceToPoint(target),
      position: target,
      hitTest: (result, _) => child.hitTest(result, position: target),
    );
  }

  /// Keeps redirected taps strictly inside the far edges, which
  /// [Size.contains] excludes.
  static const double _inset = 0.5;
}

/// Centers [badge] over [child] at [alignment], outside any clip.
///
/// A corner alignment moves the badge onto the rim of a shape with
/// [cornerRadius] — a circle or capsule when that is half the height — so
/// it sits on the glass edge instead of the bounding box's empty corner. A
/// positive `offset.dx` moves the badge toward the end edge; it mirrors in
/// right-to-left layouts along with [alignment].
///
/// The tree has the same shape whether or not [badge] is null, so a badge
/// appearing never re-inflates [child] — which would recreate native glass.
class GlassBadgeOverlay extends StatelessWidget {
  const GlassBadgeOverlay({
    required this.badge,
    required this.alignment,
    required this.offset,
    required this.child,
    this.cornerRadius = 0,
    super.key,
  });

  final Widget? badge;
  final AlignmentGeometry alignment;
  final Offset offset;
  final double cornerRadius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final direction = Directionality.maybeOf(context) ?? TextDirection.ltr;
    final badge = this.badge;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        Positioned.fill(
          child: IgnorePointer(
            child: badge == null
                ? null
                : CustomSingleChildLayout(
                    delegate: _BadgeLayout(
                      alignment: alignment.resolve(direction),
                      cornerRadius: cornerRadius,
                      offset: direction == TextDirection.rtl
                          ? Offset(-offset.dx, offset.dy)
                          : offset,
                    ),
                    child: badge,
                  ),
          ),
        ),
      ],
    );
  }
}

class _BadgeLayout extends SingleChildLayoutDelegate {
  _BadgeLayout({
    required this.alignment,
    required this.cornerRadius,
    required this.offset,
  });

  final Alignment alignment;
  final double cornerRadius;
  final Offset offset;

  /// How far a rounded corner's 45° rim point lies inside the bounding-box
  /// corner, per unit of radius: 1 − cos 45°.
  static const double _rimInset = 1 - math.sqrt1_2;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      // Room to overhang, but never the control's own size to fill.
      BoxConstraints.loose(constraints.biggest * 2);

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    var anchor = alignment.alongSize(size);
    if (alignment.x.abs() == 1 && alignment.y.abs() == 1) {
      final inset = math.min(cornerRadius, size.shortestSide / 2) * _rimInset;
      anchor = anchor.translate(-alignment.x * inset, -alignment.y * inset);
    }
    return anchor - childSize.center(Offset.zero) + offset;
  }

  @override
  bool shouldRelayout(_BadgeLayout oldDelegate) =>
      oldDelegate.alignment != alignment ||
      oldDelegate.cornerRadius != cornerRadius ||
      oldDelegate.offset != offset;
}
