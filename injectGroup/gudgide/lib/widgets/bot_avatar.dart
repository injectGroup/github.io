import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:gudgide/core/theme.dart';

enum BotShape { square, circle }

/// Character bots: square (general) / circle (travel) with optional blink.
///
/// Why widgets (not [CustomPaint]): Flutter web CanvasKit was failing shader
/// compiles on frequent CustomPaint RRect/circle redraws, flashing the screen
/// white when many bubbles each blinked on a timer.
class BotAvatar extends StatefulWidget {
  const BotAvatar({
    super.key,
    required this.shape,
    this.lookingDown = false,
    this.size = 56,
    this.animate = true,
  });

  final BotShape shape;
  final bool lookingDown;
  final double size;

  /// When false, eyes stay open (use for history bubbles to avoid blink storms).
  final bool animate;

  @override
  State<BotAvatar> createState() => _BotAvatarState();
}

class _BotAvatarState extends State<BotAvatar> {
  Timer? _blinkTimer;
  bool _eyesClosed = false;

  bool get _shouldAnimate => widget.animate && !kIsWeb;

  @override
  void initState() {
    super.initState();
    // Why: Flutter web CanvasKit still whites out under blink timer setStates
    // once welcome photos + access-gate bubbles pile up (seen at 18+ step).
    if (_shouldAnimate) _scheduleBlink();
  }

  @override
  void didUpdateWidget(covariant BotAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final wasAnimating = oldWidget.animate && !kIsWeb;
    final nowAnimating = _shouldAnimate;
    if (wasAnimating && !nowAnimating) {
      _blinkTimer?.cancel();
      _blinkTimer = null;
      if (_eyesClosed && mounted) {
        setState(() => _eyesClosed = false);
      }
    } else if (!wasAnimating && nowAnimating) {
      _scheduleBlink();
    }
  }

  void _scheduleBlink() {
    _blinkTimer?.cancel();
    if (!_shouldAnimate) return;
    // Why: longer gap than before — fewer web rasterizer hits per minute.
    _blinkTimer = Timer(
      Duration(milliseconds: 4200 + math.Random().nextInt(3200)),
      () {
        if (!mounted || !_shouldAnimate) return;
        final reduce = MediaQuery.disableAnimationsOf(context);
        if (reduce) {
          _scheduleBlink();
          return;
        }
        setState(() => _eyesClosed = true);
        _blinkTimer = Timer(const Duration(milliseconds: 120), () {
          if (!mounted) return;
          setState(() => _eyesClosed = false);
          _scheduleBlink();
        });
      },
    );
  }

  @override
  void dispose() {
    _blinkTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    // Why: circle = travel/agency → theme info blue; square keeps general green/gold.
    final fill = widget.shape == BotShape.circle
        ? GudGideTheme.agencyBotFill(brightness)
        : GudGideTheme.botFill(brightness);
    final eye = GudGideTheme.botEye(brightness);
    final pupil = GudGideTheme.botPupil(brightness);
    final eyeY = widget.lookingDown ? 0.48 : 0.38;
    final pupilDy = widget.lookingDown ? 1.5 : 0.0;
    final eyeRadius = widget.size * 0.08;

    return Semantics(
      label: widget.shape == BotShape.square
          ? 'General migration companion'
          : 'Travel agent companion',
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: fill,
            shape: widget.shape == BotShape.circle
                ? BoxShape.circle
                : BoxShape.rectangle,
            borderRadius: widget.shape == BotShape.square
                ? BorderRadius.circular(widget.size * 0.14)
                : null,
          ),
          child: Stack(
            children: [
              _eye(
                left: widget.size * 0.32 - eyeRadius,
                top: widget.size * eyeY - (_eyesClosed ? 1 : eyeRadius),
                eye: eye,
                pupil: pupil,
                eyeRadius: eyeRadius,
                pupilDy: pupilDy,
              ),
              _eye(
                left: widget.size * 0.68 - eyeRadius,
                top: widget.size * eyeY - (_eyesClosed ? 1 : eyeRadius),
                eye: eye,
                pupil: pupil,
                eyeRadius: eyeRadius,
                pupilDy: pupilDy,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _eye({
    required double left,
    required double top,
    required Color eye,
    required Color pupil,
    required double eyeRadius,
    required double pupilDy,
  }) {
    if (_eyesClosed) {
      return Positioned(
        left: left,
        top: top,
        child: Container(
          width: eyeRadius * 2,
          height: 2,
          decoration: BoxDecoration(
            color: eye,
            borderRadius: BorderRadius.circular(1),
          ),
        ),
      );
    }
    return Positioned(
      left: left,
      top: top,
      width: eyeRadius * 2,
      height: eyeRadius * 2,
      child: Stack(
        alignment: Alignment.center,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(color: eye, shape: BoxShape.circle),
            child: SizedBox(width: eyeRadius * 2, height: eyeRadius * 2),
          ),
          Transform.translate(
            offset: Offset(0, pupilDy),
            child: DecoratedBox(
              decoration: BoxDecoration(color: pupil, shape: BoxShape.circle),
              child: SizedBox(
                width: eyeRadius * 0.9,
                height: eyeRadius * 0.9,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
