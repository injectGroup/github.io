import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/liquid_glass_style.dart';
import 'adaptive_glass_surface.dart';
import 'glass_tap_target.dart';

/// Minimum hit target recommended by Apple's Human Interface Guidelines.
const double kLiquidGlassMinTapTarget = 44;

/// A capsule button backed by Apple's native Liquid Glass on iOS 26+ and a
/// frosted glass surface everywhere else.
///
/// Pressed state is a quick scale-down. A null [onPressed] renders the
/// button disabled: non-interactive, with only [child] dimmed. The glass is
/// never faded, because UIKit stops rendering glass below alpha 1.
class LiquidGlassButton extends StatefulWidget {
  const LiquidGlassButton({
    required this.child,
    required this.onPressed,
    this.style = LiquidGlassStyle.defaultStyle,
    this.height = 52,
    this.width,
    this.borderRadius,
    this.padding = const EdgeInsets.symmetric(horizontal: 24),
    this.enableHaptics = true,
    this.semanticLabel,
    this.forceTier,
    this.badge,
    this.badgeAlignment = AlignmentDirectional.topEnd,
    this.badgeOffset = Offset.zero,
    this.minTapTargetSize = kLiquidGlassMinTapTarget,
    super.key,
  });

  /// Button content, typically a [Text] or a [Row] of icon + label.
  final Widget child;

  /// Tap handler. Null renders the button disabled.
  final VoidCallback? onPressed;

  /// Glass configuration (native variant, tint, fallback look).
  final LiquidGlassStyle style;

  final double height;

  /// Fixed width; when null the capsule hugs [child] plus [padding].
  final double? width;

  /// Corner radius; defaults to a full capsule (`height / 2`).
  final double? borderRadius;

  final EdgeInsetsGeometry padding;

  /// Light haptic impact on press (iOS feel). On by default.
  final bool enableHaptics;

  /// Accessibility label. Falls back to the text inside [child].
  final String? semanticLabel;

  /// Overrides tier selection. Useful for testing/screenshots.
  final GlassTier? forceTier;

  /// Drawn over the button, outside the glass clip — typically a
  /// [LiquidGlassBadge]. Its semantic label is read after the button's.
  final Widget? badge;

  /// Where [badge] is centered: a corner alignment puts it on the glass rim
  /// at that corner. Mirrors in right-to-left layouts.
  final AlignmentGeometry badgeAlignment;

  /// Nudges [badge] from [badgeAlignment]. Positive `dx` moves toward the
  /// end edge, so it mirrors in right-to-left layouts too.
  final Offset badgeOffset;

  /// Minimum hit area, independent of the visual size: a 36-point button
  /// still receives taps across a centered 44 × 44 area. Layout is
  /// unaffected.
  final double minTapTargetSize;

  @override
  State<LiquidGlassButton> createState() => _LiquidGlassButtonState();
}

class _LiquidGlassButtonState extends State<LiquidGlassButton> {
  bool _pressed = false;

  bool get _enabled => widget.onPressed != null;

  @override
  void didUpdateWidget(LiquidGlassButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_enabled) _pressed = false;
  }

  @override
  Widget build(BuildContext context) {
    Widget result = SizedBox(
      width: widget.width,
      height: widget.height,
      child: AdaptiveGlassSurface(
        borderRadius: widget.borderRadius ?? widget.height / 2,
        style: widget.style,
        forceTier: widget.forceTier,
        child: Padding(
          padding: widget.padding,
          child: Center(
            widthFactor: widget.width == null ? 1 : null,
            // Dim the content only: alpha on the glass or any parent of it
            // stops UIKit rendering the effect.
            child: AnimatedOpacity(
              opacity: _enabled ? 1 : 0.5,
              duration: const Duration(milliseconds: 150),
              child: widget.child,
            ),
          ),
        ),
      ),
    );

    // The wrappers below are unconditional: if toggling the badge or the
    // enabled state changed the tree shape, the native glass view inside
    // would be recreated.
    result = GlassBadgeOverlay(
      badge: widget.badge,
      cornerRadius: widget.borderRadius ?? widget.height / 2,
      alignment: widget.badgeAlignment,
      offset: widget.badgeOffset,
      child: result,
    );

    result = AnimatedScale(
      scale: _pressed ? 0.95 : 1,
      duration: const Duration(milliseconds: 100),
      curve: Curves.easeOut,
      child: result,
    );

    result = GestureDetector(
      onTapDown: _enabled
          ? (_) {
              setState(() => _pressed = true);
              if (widget.enableHaptics) HapticFeedback.lightImpact();
            }
          : null,
      onTapCancel: _enabled ? () => setState(() => _pressed = false) : null,
      onTapUp: _enabled ? (_) => setState(() => _pressed = false) : null,
      onTap: widget.onPressed,
      behavior: HitTestBehavior.opaque,
      child: result,
    );

    return GlassTapTarget(
      minSize: _enabled ? Size.square(widget.minTapTargetSize) : Size.zero,
      child: Semantics(
        container: true,
        button: true,
        enabled: _enabled,
        label: widget.semanticLabel,
        child: result,
      ),
    );
  }
}

/// A circular glass icon button — native Liquid Glass on iOS 26+, frosted
/// glass elsewhere.
class LiquidGlassIconButton extends StatelessWidget {
  const LiquidGlassIconButton({
    required this.icon,
    required this.onPressed,
    this.size = 48,
    this.iconSize = 22,
    this.iconColor,
    this.style = LiquidGlassStyle.defaultStyle,
    this.enableHaptics = true,
    this.semanticLabel,
    this.forceTier,
    this.badge,
    this.badgeAlignment = AlignmentDirectional.topEnd,
    this.badgeOffset = Offset.zero,
    this.minTapTargetSize = kLiquidGlassMinTapTarget,
    super.key,
  });

  /// Typically an [Icon]; any widget works.
  final Widget icon;

  /// Tap handler. Null renders the button disabled.
  final VoidCallback? onPressed;

  /// Diameter of the circular glass surface.
  final double size;

  final double iconSize;
  final Color? iconColor;
  final LiquidGlassStyle style;

  /// Light haptic impact on press (iOS feel). On by default.
  final bool enableHaptics;

  /// Accessibility label — strongly recommended, since an icon carries no
  /// text for screen readers.
  final String? semanticLabel;

  final GlassTier? forceTier;

  /// Drawn at the button's corner, outside the glass clip — typically
  /// [LiquidGlassBadge.dot] or [LiquidGlassBadge.count].
  final Widget? badge;

  /// Where [badge] is centered: a corner alignment puts it on the glass rim
  /// at that corner. Mirrors in right-to-left layouts.
  final AlignmentGeometry badgeAlignment;

  /// Nudges [badge]; positive `dx` moves toward the end edge.
  final Offset badgeOffset;

  /// Minimum hit area, independent of [size]. Layout is unaffected.
  final double minTapTargetSize;

  @override
  Widget build(BuildContext context) {
    return LiquidGlassButton(
      onPressed: onPressed,
      style: style,
      width: size,
      height: size,
      borderRadius: size / 2,
      padding: EdgeInsets.zero,
      enableHaptics: enableHaptics,
      semanticLabel: semanticLabel,
      forceTier: forceTier,
      badge: badge,
      badgeAlignment: badgeAlignment,
      badgeOffset: badgeOffset,
      minTapTargetSize: minTapTargetSize,
      child: IconTheme.merge(
        data: IconThemeData(size: iconSize, color: iconColor),
        child: icon,
      ),
    );
  }
}
