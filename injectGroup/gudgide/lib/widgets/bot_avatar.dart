import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/services/bot_sentiment.dart';
import 'package:gudgide/widgets/bot_presence.dart';

enum BotShape { square, circle }

/// Character bots: square (general) / circle (travel) with expressive faces.
///
/// Why widgets (not heavy [CustomPaint] blink loops): Flutter web CanvasKit
/// flashed white when many history bubbles each blinked on a timer. Only
/// [animate] avatars blink + track gaze; history stays static.
class BotAvatar extends StatefulWidget {
  const BotAvatar({
    super.key,
    required this.shape,
    this.lookingDown = false,
    this.size = 56,
    this.animate = true,
    this.mood,
    this.trackGaze = true,
  });

  final BotShape shape;
  final bool lookingDown;
  final double size;

  /// When false, eyes stay open (use for history bubbles to avoid blink storms).
  final bool animate;

  /// Overrides [BotPresence] mood when set (e.g. per-message history).
  final BotMood? mood;

  /// Follow the latest screen tap when [BotPresence] is available.
  final bool trackGaze;

  @override
  State<BotAvatar> createState() => _BotAvatarState();
}

class _BotAvatarState extends State<BotAvatar> {
  final GlobalKey _faceKey = GlobalKey();
  Timer? _blinkTimer;
  bool _eyesClosed = false;
  Offset _pupilNudge = Offset.zero;
  Offset? _lastPointer;

  bool get _shouldAnimate => widget.animate;

  @override
  void initState() {
    super.initState();
    if (_shouldAnimate) _scheduleBlink();
  }

  @override
  void didUpdateWidget(covariant BotAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animate && !widget.animate) {
      _blinkTimer?.cancel();
      _blinkTimer = null;
      if (_eyesClosed && mounted) {
        setState(() => _eyesClosed = false);
      }
    } else if (!oldWidget.animate && widget.animate) {
      _scheduleBlink();
    }
    if (oldWidget.lookingDown != widget.lookingDown) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _applyGaze(_lastPointer);
      });
    }
  }

  void _scheduleBlink() {
    _blinkTimer?.cancel();
    if (!_shouldAnimate) return;
    // Why: human-ish interval ~3–7s; only the active avatar schedules this.
    _blinkTimer = Timer(
      Duration(milliseconds: 2800 + math.Random().nextInt(4200)),
      () {
        if (!mounted || !_shouldAnimate) return;
        final reduce = MediaQuery.disableAnimationsOf(context);
        if (reduce) {
          _scheduleBlink();
          return;
        }
        setState(() => _eyesClosed = true);
        _blinkTimer = Timer(const Duration(milliseconds: 140), () {
          if (!mounted) return;
          setState(() => _eyesClosed = false);
          _scheduleBlink();
        });
      },
    );
  }

  void _applyGaze(Offset? pointerGlobal) {
    if (!mounted) return;
    if (widget.lookingDown) {
      final next = Offset(0, widget.size * 0.08);
      if (next != _pupilNudge) setState(() => _pupilNudge = next);
      return;
    }
    if (!widget.trackGaze || !_shouldAnimate || pointerGlobal == null) {
      if (_pupilNudge != Offset.zero) setState(() => _pupilNudge = Offset.zero);
      return;
    }
    final box = _faceKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final center = box.localToGlobal(box.size.center(Offset.zero));
    final delta = pointerGlobal - center;
    final maxNudge = widget.size * 0.07;
    final distance = delta.distance;
    final next = distance < 1
        ? Offset.zero
        : Offset(
            (delta.dx / distance) * maxNudge,
            (delta.dy / distance) * maxNudge,
          );
    if ((next - _pupilNudge).distance > 0.35) {
      setState(() => _pupilNudge = next);
    }
  }

  @override
  void dispose() {
    _blinkTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final presence = BotPresence.maybeOf(context);
    final mood = widget.mood ?? presence?.mood ?? BotMood.neutral;
    final pointer = presence?.pointerGlobal;
    if (pointer != _lastPointer) {
      _lastPointer = pointer;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _applyGaze(pointer);
      });
    }

    final brightness = Theme.of(context).brightness;
    // Why: square = general gold; circle = agency theme-blue (distinct roles).
    final fill = widget.shape == BotShape.circle
        ? GudGideTheme.agencyBotFill(brightness)
        : GudGideTheme.botFill(brightness);
    final eyeWhite = GudGideTheme.botEye(brightness);
    final pupil = GudGideTheme.botPupil(brightness);
    final lip = brightness == Brightness.dark
        ? GudGideColors.cream
        : GudGideColors.secondaryBackground;

    // Large eyes that dominate the face (~42% of face each).
    final eyeDiameter = widget.size * 0.42;
    final eyeTop = widget.size * 0.14;
    final leftEyeLeft = widget.size * 0.06;
    final rightEyeLeft = widget.size * 0.52;
    final mouthTop = widget.size * 0.72;

    return Semantics(
      label: widget.shape == BotShape.square
          ? 'General migration companion'
          : 'Travel agent companion',
      child: SizedBox(
        key: _faceKey,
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
            clipBehavior: Clip.hardEdge,
            children: [
              _eye(
                left: leftEyeLeft,
                top: eyeTop,
                diameter: eyeDiameter,
                eyeWhite: eyeWhite,
                pupil: pupil,
              ),
              _eye(
                left: rightEyeLeft,
                top: eyeTop,
                diameter: eyeDiameter,
                eyeWhite: eyeWhite,
                pupil: pupil,
              ),
              Positioned(
                left: widget.size * 0.28,
                top: mouthTop,
                width: widget.size * 0.44,
                height: widget.size * 0.18,
                child: _Lips(mood: mood, color: lip),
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
    required double diameter,
    required Color eyeWhite,
    required Color pupil,
  }) {
    if (_eyesClosed) {
      return Positioned(
        left: left,
        top: top + diameter * 0.42,
        child: Container(
          width: diameter,
          height: math.max(2.5, diameter * 0.08),
          decoration: BoxDecoration(
            color: eyeWhite.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(999),
          ),
        ),
      );
    }

    final pupilSize = diameter * 0.46;
    final maxInside = (diameter - pupilSize) / 2 - 1;
    final clampedNudge = Offset(
      _pupilNudge.dx.clamp(-maxInside, maxInside),
      _pupilNudge.dy.clamp(-maxInside, maxInside),
    );

    return Positioned(
      left: left,
      top: top,
      width: diameter,
      height: diameter,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: eyeWhite,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 2,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: Center(
          child: Transform.translate(
            offset: clampedNudge,
            child: Stack(
              alignment: Alignment.center,
              children: [
                DecoratedBox(
                  decoration:
                      BoxDecoration(color: pupil, shape: BoxShape.circle),
                  child: SizedBox(width: pupilSize, height: pupilSize),
                ),
                Positioned(
                  left: pupilSize * 0.18,
                  top: pupilSize * 0.14,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: eyeWhite.withValues(alpha: 0.85),
                      shape: BoxShape.circle,
                    ),
                    child: SizedBox(
                      width: pupilSize * 0.22,
                      height: pupilSize * 0.22,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Lips extends StatelessWidget {
  const _Lips({required this.mood, required this.color});

  final BotMood mood;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _LipsPainter(mood: mood, color: color),
    );
  }
}

/// Single small paint for mouth curves — not used for blink storms.
class _LipsPainter extends CustomPainter {
  _LipsPainter({required this.mood, required this.color});

  final BotMood mood;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(2.0, size.height * 0.18)
      ..strokeCap = StrokeCap.round;

    final path = Path();
    final leftX = size.width * 0.12;
    final rightX = size.width * 0.88;

    switch (mood) {
      case BotMood.neutral:
        path.moveTo(leftX, size.height * 0.45);
        path.lineTo(rightX, size.height * 0.45);
      case BotMood.happy:
        path.moveTo(leftX, size.height * 0.28);
        path.quadraticBezierTo(
          size.width * 0.5,
          size.height * 0.95,
          rightX,
          size.height * 0.28,
        );
      case BotMood.sad:
        path.moveTo(leftX, size.height * 0.72);
        path.quadraticBezierTo(
          size.width * 0.5,
          size.height * 0.05,
          rightX,
          size.height * 0.72,
        );
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _LipsPainter oldDelegate) =>
      oldDelegate.mood != mood || oldDelegate.color != color;
}
