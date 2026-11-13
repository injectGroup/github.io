import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/services/bot_sentiment.dart';
import 'package:gudgide/widgets/bot_presence.dart';

enum BotShape { square, circle }

/// Character bots: square (general) / circle (travel) with expressive faces.
///
/// Visual language: glossy toy plastic (rounded cube / sphere) with vertical
/// pill eyes — Grok-like idle bob/sway when [animate] is true.
///
/// Why widgets (not heavy [CustomPaint] blink loops): Flutter web CanvasKit
/// flashed white when many history bubbles each blinked on a timer. Only
/// [animate] avatars blink + track gaze + idle; history stays static.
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

  /// When false, eyes stay open and idle motion is off (history bubbles).
  final bool animate;

  /// Overrides [BotPresence] mood when set (e.g. per-message history).
  final BotMood? mood;

  /// Follow the latest screen tap when [BotPresence] is available.
  final bool trackGaze;

  @override
  State<BotAvatar> createState() => _BotAvatarState();
}

class _BotAvatarState extends State<BotAvatar>
    with SingleTickerProviderStateMixin {
  final GlobalKey _faceKey = GlobalKey();
  Timer? _blinkTimer;
  bool _eyesClosed = false;
  Offset _pupilNudge = Offset.zero;
  Offset? _lastPointer;
  AnimationController? _idle;

  bool get _shouldAnimate => widget.animate;

  @override
  void initState() {
    super.initState();
    if (_shouldAnimate) {
      _startIdle();
      _scheduleBlink();
    }
  }

  @override
  void didUpdateWidget(covariant BotAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animate && !widget.animate) {
      _blinkTimer?.cancel();
      _blinkTimer = null;
      _idle?.dispose();
      _idle = null;
      if (_eyesClosed && mounted) {
        setState(() => _eyesClosed = false);
      }
    } else if (!oldWidget.animate && widget.animate) {
      _startIdle();
      _scheduleBlink();
    }
    if (oldWidget.lookingDown != widget.lookingDown) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _applyGaze(_lastPointer);
      });
    }
  }

  void _startIdle() {
    _idle?.dispose();
    // Why: Grok-like soft float — long ease cycle, tiny amplitude.
    _idle = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat(reverse: true);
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
      final next = Offset(0, widget.size * 0.06);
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
    final maxNudge = widget.size * 0.055;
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
    _idle?.dispose();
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
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final gloss = widget.shape == BotShape.circle
        ? _agencyGloss(brightness)
        : _generalGloss(brightness);
    final eyeWhite = GudGideTheme.botEye(brightness);
    final lip = brightness == Brightness.dark
        ? GudGideColors.cream
        : GudGideColors.secondaryBackground;

    final face = Semantics(
      label: widget.shape == BotShape.square
          ? 'General migration companion'
          : 'Travel agent companion',
      child: SizedBox(
        key: _faceKey,
        width: widget.size,
        height: widget.size,
        child: _GlossyBody(
          size: widget.size,
          shape: widget.shape,
          gloss: gloss,
          child: Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              _pillEye(
                left: widget.size * 0.22,
                eyeWhite: eyeWhite,
              ),
              _pillEye(
                left: widget.size * 0.58,
                eyeWhite: eyeWhite,
              ),
              Positioned(
                left: widget.size * 0.28,
                top: widget.size * 0.72,
                width: widget.size * 0.44,
                height: widget.size * 0.16,
                child: _Lips(mood: mood, color: lip),
              ),
            ],
          ),
        ),
      ),
    );

    final idle = _idle;
    if (!_shouldAnimate || reduceMotion || idle == null) {
      return face;
    }

    // Why: shared Grok-like life — soft bob + slight sway; launch no longer
    // needs its own scale pulse on top of this.
    return AnimatedBuilder(
      animation: idle,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(idle.value);
        final bob = (t - 0.5) * widget.size * 0.07;
        final sway = (t - 0.5) * 0.09;
        return Transform.translate(
          offset: Offset(0, -bob),
          child: Transform.rotate(
            angle: sway,
            child: child,
          ),
        );
      },
      child: face,
    );
  }

  Widget _pillEye({
    required double left,
    required Color eyeWhite,
  }) {
    final eyeW = widget.size * 0.20;
    final eyeH = widget.size * 0.36;
    final eyeTop = widget.size * 0.28;

    if (_eyesClosed) {
      return Positioned(
        left: left,
        top: eyeTop + eyeH * 0.42,
        child: Container(
          width: eyeW,
          height: math.max(2.5, eyeH * 0.1),
          decoration: BoxDecoration(
            color: eyeWhite.withValues(alpha: 0.95),
            borderRadius: BorderRadius.circular(999),
          ),
        ),
      );
    }

    final maxInsideX = eyeW * 0.12;
    final maxInsideY = eyeH * 0.18;
    final clampedNudge = Offset(
      _pupilNudge.dx.clamp(-maxInsideX, maxInsideX),
      _pupilNudge.dy.clamp(-maxInsideY, maxInsideY),
    );

    return Positioned(
      left: left,
      top: eyeTop,
      width: eyeW,
      height: eyeH,
      child: Transform.translate(
        offset: clampedNudge,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: eyeWhite,
            borderRadius: BorderRadius.circular(999),
            boxShadow: [
              // Soft emboss so pills sit on the glossy face.
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.18),
                blurRadius: widget.size * 0.03,
                offset: Offset(0, widget.size * 0.015),
              ),
              BoxShadow(
                color: Colors.white.withValues(alpha: 0.55),
                blurRadius: widget.size * 0.02,
                offset: Offset(-widget.size * 0.008, -widget.size * 0.008),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Mid / highlight / shade for the glossy plastic shell.
class _BotGloss {
  const _BotGloss({
    required this.mid,
    required this.highlight,
    required this.shade,
    required this.rim,
  });

  final Color mid;
  final Color highlight;
  final Color shade;
  final Color rim;
}

_BotGloss _generalGloss(Brightness brightness) {
  // Why: reference toy is pastel glossy yellow — brighter than brand primary
  // brown-gold so the cube reads as 3D plastic, not a flat chip.
  if (brightness == Brightness.dark) {
    return const _BotGloss(
      mid: Color(0xFFE8B84A),
      highlight: Color(0xFFFFF0B8),
      shade: Color(0xFFB48307),
      rim: Color(0xFF8A6500),
    );
  }
  return const _BotGloss(
    mid: Color(0xFFF2C94C),
    highlight: Color(0xFFFFF6D0),
    shade: Color(0xFFD4A017),
    rim: Color(0xFF9A7400),
  );
}

_BotGloss _agencyGloss(Brightness brightness) {
  if (brightness == Brightness.dark) {
    return const _BotGloss(
      mid: GudGideColors.infoBright,
      highlight: Color(0xFF8EC5DE),
      shade: Color(0xFF1E5A78),
      rim: Color(0xFF0F3A50),
    );
  }
  return const _BotGloss(
    mid: Color(0xFF2A6F94),
    highlight: Color(0xFF7EB8D4),
    shade: GudGideColors.info,
    rim: Color(0xFF001F30),
  );
}

class _GlossyBody extends StatelessWidget {
  const _GlossyBody({
    required this.size,
    required this.shape,
    required this.gloss,
    required this.child,
  });

  final double size;
  final BotShape shape;
  final _BotGloss gloss;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isCircle = shape == BotShape.circle;
    // Why: ~38% radius reads as a soft rounded cube (reference), not a tile.
    final radius = BorderRadius.circular(size * 0.38);

    return DecoratedBox(
      decoration: BoxDecoration(
        shape: isCircle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: isCircle ? null : radius,
        boxShadow: [
          BoxShadow(
            color: gloss.rim.withValues(alpha: 0.35),
            blurRadius: size * 0.12,
            offset: Offset(0, size * 0.06),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: isCircle ? BorderRadius.circular(size) : radius,
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                shape: isCircle ? BoxShape.circle : BoxShape.rectangle,
                borderRadius: isCircle ? null : radius,
                gradient: LinearGradient(
                  begin: const Alignment(-0.85, -0.95),
                  end: const Alignment(0.75, 1.05),
                  colors: [
                    gloss.highlight,
                    gloss.mid,
                    gloss.shade,
                  ],
                  stops: const [0.0, 0.45, 1.0],
                ),
              ),
            ),
            // Specular sheen — grazing highlight on the upper rim.
            Positioned(
              left: size * 0.08,
              top: size * 0.05,
              width: size * 0.72,
              height: size * 0.34,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(size * 0.4),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Colors.white.withValues(alpha: 0.72),
                      Colors.white.withValues(alpha: 0.12),
                      Colors.white.withValues(alpha: 0.0),
                    ],
                    stops: const [0.0, 0.35, 1.0],
                  ),
                ),
              ),
            ),
            // Soft contact shade along the lower edge for depth.
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: size * 0.28,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      gloss.rim.withValues(alpha: 0.28),
                    ],
                  ),
                ),
              ),
            ),
            child,
          ],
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
      ..color = color.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.8, size.height * 0.16)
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
