import 'package:flutter/widgets.dart';

/// Glyph state passed to [LiquidGlassNavGlyphBuilder].
@immutable
class LiquidGlassNavGlyph {
  const LiquidGlassNavGlyph({
    required this.color,
    required this.size,
    this.selected = false,
  });

  /// Already-resolved color for this paint pass (selected / unselected /
  /// inside-pill / outside-pill).
  final Color color;

  /// Layout box for the glyph.
  final double size;

  /// Whether this pass is the selected/active art.
  final bool selected;
}

/// Builds custom tab art (SVG, PNG, badge, …).
typedef LiquidGlassNavGlyphBuilder = Widget Function(
  BuildContext context,
  LiquidGlassNavGlyph glyph,
);

/// A single destination in [LiquidGlassBottomNav].
///
/// Prefer [LiquidGlassNavItem.custom] with an [iconBuilder] when you need
/// SVG / asset icons that must tint correctly under the liquid morph pill.
@immutable
class LiquidGlassNavItem {
  const LiquidGlassNavItem({
    required this.label,
    required this.icon,
    this.activeIcon,
    this.onTap,
  }) : iconBuilder = null;

  /// Icon drawn entirely by [iconBuilder] — no [Icon] widget required.
  /// Leave [label] empty for icon-only tabs.
  const LiquidGlassNavItem.custom({
    required LiquidGlassNavGlyphBuilder this.iconBuilder,
    this.label = '',
    this.onTap,
  })  : icon = const SizedBox.shrink(),
        activeIcon = null;

  final String label;

  /// Icon shown when this destination is inactive (and active, if
  /// [activeIcon] is not provided). Ignored when [iconBuilder] is set.
  final Widget icon;

  /// Optional icon shown when this destination is active. Ignored when
  /// [iconBuilder] is set.
  final Widget? activeIcon;

  /// Custom glyph builder. When set, [icon] / [activeIcon] are ignored.
  final LiquidGlassNavGlyphBuilder? iconBuilder;

  /// Optional side-effect invoked before the selected index changes.
  final VoidCallback? onTap;
}
