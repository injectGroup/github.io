import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/liquid_glass_style.dart';
import 'adaptive_glass_surface.dart';
import 'glass_tap_target.dart';
import 'liquid_glass_buttons.dart' show kLiquidGlassMinTapTarget;

/// One action in a [LiquidGlassActionGroup].
@immutable
class LiquidGlassAction {
  const LiquidGlassAction({
    required this.icon,
    required this.onPressed,
    this.semanticLabel,
    this.badge,
    this.badgeAlignment = AlignmentDirectional.topEnd,
    this.badgeOffset = Offset.zero,
  });

  /// Typically an [Icon].
  final Widget icon;

  /// Tap handler. Null disables this action (its icon dims).
  final VoidCallback? onPressed;

  /// Accessibility label — strongly recommended for icon-only actions.
  final String? semanticLabel;

  /// Drawn at the icon's corner — typically a [LiquidGlassBadge].
  final Widget? badge;

  /// Where [badge] sits relative to the icon; mirrors in RTL layouts.
  final AlignmentGeometry badgeAlignment;

  /// Nudges [badge]; positive `dx` moves toward the end edge.
  final Offset badgeOffset;
}

/// Several icon actions sharing one glass capsule — one native glass view
/// instead of one per action, like grouped toolbar buttons on iOS 26.
///
/// Each action keeps its own hit target, press feedback, accessibility
/// node, and optional badge.
///
/// ```dart
/// LiquidGlassActionGroup(
///   actions: [
///     LiquidGlassAction(
///       icon: const Icon(Icons.support_agent),
///       semanticLabel: 'Support',
///       badge: const LiquidGlassBadge.dot(),
///       onPressed: openSupport,
///     ),
///     LiquidGlassAction(
///       icon: const Icon(Icons.notifications_none),
///       semanticLabel: 'Notifications',
///       badge: LiquidGlassBadge.count(unread),
///       onPressed: openNotifications,
///     ),
///   ],
/// )
/// ```
class LiquidGlassActionGroup extends StatelessWidget {
  const LiquidGlassActionGroup({
    required this.actions,
    this.height = 44,
    this.itemWidth,
    this.iconSize = 22,
    this.iconColor,
    this.style = LiquidGlassStyle.defaultStyle,
    this.enableHaptics = true,
    this.minTapTargetSize = kLiquidGlassMinTapTarget,
    this.forceTier,
    super.key,
  });

  final List<LiquidGlassAction> actions;

  /// Capsule height.
  final double height;

  /// Width of each action slot; defaults to [height].
  final double? itemWidth;

  final double iconSize;
  final Color? iconColor;
  final LiquidGlassStyle style;

  /// Light haptic impact on press (iOS feel). On by default.
  final bool enableHaptics;

  /// Minimum hit height of the group, independent of [height]. Layout is
  /// unaffected, and actions never take taps from their neighbors.
  final double minTapTargetSize;

  final GlassTier? forceTier;

  @override
  Widget build(BuildContext context) {
    final slotWidth = itemWidth ?? height;
    // One expanded target for the whole group: taps above or below it keep
    // their horizontal position and land on the action under the finger.
    return GlassTapTarget(
      minSize: Size.square(minTapTargetSize),
      child: SizedBox(
        height: height,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: AdaptiveGlassSurface(
                borderRadius: height / 2,
                style: style,
                forceTier: forceTier,
                child: const SizedBox.expand(),
              ),
            ),
            // Actions sit beside the surface rather than inside it, so the
            // fallback's clip can't cut off badges or hit targets.
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final action in actions)
                  _GroupAction(
                    action: action,
                    width: slotWidth,
                    height: height,
                    iconSize: iconSize,
                    iconColor: iconColor,
                    enableHaptics: enableHaptics,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _GroupAction extends StatefulWidget {
  const _GroupAction({
    required this.action,
    required this.width,
    required this.height,
    required this.iconSize,
    required this.iconColor,
    required this.enableHaptics,
  });

  final LiquidGlassAction action;
  final double width;
  final double height;
  final double iconSize;
  final Color? iconColor;
  final bool enableHaptics;

  @override
  State<_GroupAction> createState() => _GroupActionState();
}

class _GroupActionState extends State<_GroupAction> {
  bool _pressed = false;

  bool get _enabled => widget.action.onPressed != null;

  @override
  void didUpdateWidget(_GroupAction oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_enabled) _pressed = false;
  }

  @override
  Widget build(BuildContext context) {
    final action = widget.action;

    Widget icon = AnimatedOpacity(
      opacity: _enabled ? 1 : 0.5,
      duration: const Duration(milliseconds: 150),
      child: IconTheme.merge(
        data: IconThemeData(size: widget.iconSize, color: widget.iconColor),
        child: action.icon,
      ),
    );
    icon = GlassBadgeOverlay(
      badge: action.badge,
      alignment: action.badgeAlignment,
      offset: action.badgeOffset,
      child: icon,
    );

    final result = SizedBox(
      width: widget.width,
      height: widget.height,
      child: Center(
        child: AnimatedScale(
          scale: _pressed ? 0.85 : 1,
          duration: const Duration(milliseconds: 100),
          curve: Curves.easeOut,
          child: icon,
        ),
      ),
    );

    return Semantics(
      container: true,
      button: true,
      enabled: _enabled,
      label: action.semanticLabel,
      child: GestureDetector(
        onTapDown: _enabled
            ? (_) {
                setState(() => _pressed = true);
                if (widget.enableHaptics) HapticFeedback.lightImpact();
              }
            : null,
        onTapCancel: _enabled ? () => setState(() => _pressed = false) : null,
        onTapUp: _enabled ? (_) => setState(() => _pressed = false) : null,
        onTap: action.onPressed,
        behavior: HitTestBehavior.opaque,
        child: result,
      ),
    );
  }
}
