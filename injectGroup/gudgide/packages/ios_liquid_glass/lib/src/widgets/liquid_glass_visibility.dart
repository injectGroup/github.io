import 'package:flutter/widgets.dart';

/// Shows and hides glass by scaling it, never by fading it.
///
/// UIKit can't render native Liquid Glass under a parent whose alpha is
/// below 1, so [Opacity], [AnimatedOpacity], and [FadeTransition] break the
/// effect for the whole animation. This scales [child] in and out from
/// [alignment] instead. Once hidden, [child] stops painting but stays
/// mounted, so showing it again doesn't recreate the native view.
///
/// ```dart
/// LiquidGlassVisibility(
///   visible: hasUnsavedChanges,
///   alignment: AlignmentDirectional.centerEnd,
///   child: LiquidGlassButton(onPressed: save, child: Text('Save')),
/// )
/// ```
class LiquidGlassVisibility extends StatefulWidget {
  const LiquidGlassVisibility({
    required this.visible,
    required this.child,
    this.duration = const Duration(milliseconds: 280),
    this.reverseDuration = const Duration(milliseconds: 180),
    this.curve = Curves.easeOutBack,
    this.reverseCurve = Curves.easeInCubic,
    this.alignment = Alignment.center,
    this.maintainSize = false,
    super.key,
  });

  final bool visible;
  final Widget child;

  /// Show animation length.
  final Duration duration;

  /// Hide animation length.
  final Duration reverseDuration;

  /// Show curve; the default overshoots slightly, like iOS.
  final Curve curve;

  /// Hide curve.
  final Curve reverseCurve;

  /// Where the scale animation grows from, e.g.
  /// [AlignmentDirectional.centerEnd] for a trailing app-bar action.
  final AlignmentGeometry alignment;

  /// Whether a hidden [child] keeps its layout space. When false, the space
  /// collapses once the hide animation finishes.
  final bool maintainSize;

  @override
  State<LiquidGlassVisibility> createState() => _LiquidGlassVisibilityState();
}

class _LiquidGlassVisibilityState extends State<LiquidGlassVisibility>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
    reverseDuration: widget.reverseDuration,
    value: widget.visible ? 1 : 0,
  )..addStatusListener(_onStatus);

  late final CurvedAnimation _scale = CurvedAnimation(
    parent: _controller,
    curve: widget.curve,
    reverseCurve: widget.reverseCurve,
  );

  void _onStatus(AnimationStatus status) {
    // Only the dismissed <-> animating transition changes the tree.
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(LiquidGlassVisibility oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controller
      ..duration = widget.duration
      ..reverseDuration = widget.reverseDuration;
    _scale
      ..curve = widget.curve
      ..reverseCurve = widget.reverseCurve;
    if (widget.visible != oldWidget.visible) {
      if (widget.visible) {
        _controller.forward();
      } else {
        _controller.reverse();
      }
    }
  }

  @override
  void dispose() {
    _scale.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hidden = !widget.visible && _controller.isDismissed;
    final direction = Directionality.maybeOf(context) ?? TextDirection.ltr;
    return Visibility(
      visible: !hidden,
      maintainState: true,
      maintainAnimation: true,
      maintainSize: widget.maintainSize,
      child: IgnorePointer(
        ignoring: !widget.visible,
        child: ScaleTransition(
          scale: _scale,
          alignment: widget.alignment.resolve(direction),
          child: widget.child,
        ),
      ),
    );
  }
}
