import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:gudgide/core/theme.dart';

enum BotShape { square, circle }

/// Character bots: square (general) / circle (travel) with blink + look-at-typing.
class BotAvatar extends StatefulWidget {
  const BotAvatar({
    super.key,
    required this.shape,
    this.lookingDown = false,
    this.size = 56,
  });

  final BotShape shape;
  final bool lookingDown;
  final double size;

  @override
  State<BotAvatar> createState() => _BotAvatarState();
}

class _BotAvatarState extends State<BotAvatar> {
  Timer? _blinkTimer;
  bool _eyesClosed = false;

  @override
  void initState() {
    super.initState();
    _scheduleBlink();
  }

  void _scheduleBlink() {
    _blinkTimer?.cancel();
    _blinkTimer = Timer(
      Duration(milliseconds: 2200 + math.Random().nextInt(1800)),
      () async {
        if (!mounted) return;
        final reduce = MediaQuery.disableAnimationsOf(context);
        if (!reduce) {
          setState(() => _eyesClosed = true);
          await Future<void>.delayed(const Duration(milliseconds: 110));
          if (!mounted) return;
          setState(() => _eyesClosed = false);
        }
        if (mounted) _scheduleBlink();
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
    return Semantics(
      label: widget.shape == BotShape.square
          ? 'General migration companion'
          : 'Travel agent companion',
      child: CustomPaint(
        size: Size.square(widget.size),
        painter: _BotPainter(
          shape: widget.shape,
          eyesClosed: _eyesClosed,
          lookingDown: widget.lookingDown,
          fill: GudGuideTheme.botFill(brightness),
          eye: GudGuideTheme.botEye(brightness),
          pupil: GudGuideTheme.botPupil(brightness),
        ),
      ),
    );
  }
}

class _BotPainter extends CustomPainter {
  _BotPainter({
    required this.shape,
    required this.eyesClosed,
    required this.lookingDown,
    required this.fill,
    required this.eye,
    required this.pupil,
  });

  final BotShape shape;
  final bool eyesClosed;
  final bool lookingDown;
  final Color fill;
  final Color eye;
  final Color pupil;

  @override
  void paint(Canvas canvas, Size size) {
    final fillPaint = Paint()..color = fill;
    final r = Rect.fromLTWH(0, 0, size.width, size.height);
    if (shape == BotShape.circle) {
      canvas.drawOval(r, fillPaint);
    } else {
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(8)),
        fillPaint,
      );
    }

    final eyeY = lookingDown ? size.height * 0.48 : size.height * 0.38;
    final eyePaint = Paint()..color = eye;
    final left = Offset(size.width * 0.32, eyeY);
    final right = Offset(size.width * 0.68, eyeY);
    if (eyesClosed) {
      final line = Paint()
        ..color = eye
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(left.translate(-6, 0), left.translate(6, 0), line);
      canvas.drawLine(right.translate(-6, 0), right.translate(6, 0), line);
    } else {
      canvas.drawCircle(left, 4.5, eyePaint);
      canvas.drawCircle(right, 4.5, eyePaint);
      final pupilPaint = Paint()..color = pupil;
      final pupilDy = lookingDown ? 1.5 : 0.0;
      canvas.drawCircle(left.translate(0, pupilDy), 2, pupilPaint);
      canvas.drawCircle(right.translate(0, pupilDy), 2, pupilPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _BotPainter oldDelegate) =>
      oldDelegate.eyesClosed != eyesClosed ||
      oldDelegate.lookingDown != lookingDown ||
      oldDelegate.shape != shape ||
      oldDelegate.fill != fill ||
      oldDelegate.eye != eye ||
      oldDelegate.pupil != pupil;
}
