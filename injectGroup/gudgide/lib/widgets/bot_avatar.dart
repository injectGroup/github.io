import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/services/bot_sentiment.dart';
import 'package:gudgide/widgets/bot_presence.dart';

enum BotShape { square, circle }

/// Character bots: square (general) / circle (travel) with expressive faces.
///
/// Visual language: glossy toy plastic shell stays fixed; white scleras with
/// clipped pupils and mood lips live inside the clipped shape (Grok sample:
/// features sit on a stagnant orb — the outer square/circle does not rotate).
///
/// Why widgets (not heavy [CustomPaint] blink loops on every history row):
/// Flutter web CanvasKit flashed white when many history bubbles each blinked
/// on a timer. Only [animate] avatars blink + track gaze + idle; history stays
/// static.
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

  /// Follow the latest screen pointer when [BotPresence] is available.
  final bool trackGaze;

  @override
  State<BotAvatar> createState() => _BotAvatarState();
}

class _BotAvatarState extends State<BotAvatar>
    with TickerProviderStateMixin {
  final GlobalKey _faceKey = GlobalKey();
  Timer? _blinkTimer;
  bool _eyesClosed = false;

  /// Normalized pupil target inside each sclera (−1…1).
  Offset _pupilLook = Offset.zero;
  Offset? _lastPointer;
  BotMood? _lastMood;
  AnimationController? _idle;
  AnimationController? _mouth;

  bool get _shouldAnimate => widget.animate;

  @override
  void initState() {
    super.initState();
    _mouth = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    )..value = 1;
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
      _setPupilLook(const Offset(0, 1));
      return;
    }
    if (!widget.trackGaze || !_shouldAnimate || pointerGlobal == null) {
      _setPupilLook(Offset.zero);
      return;
    }
    final box = _faceKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final center = box.localToGlobal(box.size.center(Offset.zero));
    final delta = pointerGlobal - center;
    final distance = delta.distance;
    // Why: unit direction only — travel is capped inside each sclera clip.
    final next = distance < 1
        ? Offset.zero
        : Offset(delta.dx / distance, delta.dy / distance);
    _setPupilLook(next);
  }

  void _setPupilLook(Offset next) {
    if ((next - _pupilLook).distance < 0.04) return;
    setState(() => _pupilLook = next);
  }

  @override
  void dispose() {
    _blinkTimer?.cancel();
    _idle?.dispose();
    _mouth?.dispose();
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
    final pupil = GudGideTheme.botEye(brightness);
    final lip = brightness == Brightness.dark
        ? GudGideColors.cream
        : GudGideColors.secondaryBackground;

    // Why: reduced motion locks a friendly neutral face — no blink/wince/gaze.
    final effectiveMood =
        reduceMotion ? BotMood.neutral : mood;
    if (_lastMood != effectiveMood) {
      _lastMood = effectiveMood;
      // Why: defer — AnimationController notify during build asserts.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _mouth?.forward(from: 0);
      });
    }
    final pupilLook =
        reduceMotion ? Offset.zero : _pupilLook;
    final blinking = !reduceMotion && _shouldAnimate && _eyesClosed;

    final features = Stack(
      clipBehavior: Clip.none,
      children: [
        _scleraEye(
          left: widget.size * 0.20,
          pupilColor: pupil,
          mood: effectiveMood,
          blinking: blinking,
          look: pupilLook,
          reduceMotion: reduceMotion,
        ),
        _scleraEye(
          left: widget.size * 0.56,
          pupilColor: pupil,
          mood: effectiveMood,
          blinking: blinking,
          look: pupilLook,
          reduceMotion: reduceMotion,
        ),
        Positioned(
          left: widget.size * 0.28,
          top: widget.size * 0.72,
          width: widget.size * 0.44,
          height: widget.size * 0.16,
          child: _Lips(
            mood: effectiveMood,
            color: lip,
            progress: reduceMotion ? 1.0 : (_mouth?.value ?? 1.0),
            listenable: reduceMotion ? null : _mouth,
          ),
        ),
      ],
    );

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
          child: features,
        ),
      ),
    );

    final idle = _idle;
    if (!_shouldAnimate || reduceMotion || idle == null) {
      return face;
    }

    // Soft float only — no shell rotation; gaze lives inside the scleras.
    return AnimatedBuilder(
      animation: idle,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(idle.value);
        final bob = (t - 0.5) * widget.size * 0.05;
        return Transform.translate(
          offset: Offset(0, -bob),
          child: child,
        );
      },
      child: face,
    );
  }

  /// White sclera with hard clip; only the pupil translates for gaze.
  Widget _scleraEye({
    required double left,
    required Color pupilColor,
    required BotMood mood,
    required bool blinking,
    required Offset look,
    required bool reduceMotion,
  }) {
    final eyeW = widget.size * 0.24;
    final eyeHBase = widget.size * 0.30;
    final eyeTop = widget.size * 0.30;

    // Why: blink → sliver; concern → squint; shock → taller open eye.
    final heightScale = blinking
        ? 0.08
        : switch (mood) {
            BotMood.concern => 0.48,
            BotMood.shock => 1.12,
            _ => 1.0,
          };
    final eyeH = eyeHBase * heightScale;
    final pupilSize = eyeW * (mood == BotMood.shock ? 0.42 : 0.48);
    final maxTravelX = math.max(0.0, (eyeW - pupilSize) * 0.5);
    final maxTravelY = math.max(0.0, (eyeH - pupilSize) * 0.5);
    final pupilOffset = Offset(
      look.dx * maxTravelX,
      look.dy * maxTravelY,
    );

    return Positioned(
      left: left,
      top: eyeTop + (eyeHBase - eyeH) * 0.5,
      child: AnimatedContainer(
        duration: reduceMotion
            ? Duration.zero
            : Duration(milliseconds: blinking ? 90 : 220),
        curve: Curves.easeInOut,
        width: eyeW,
        height: math.max(2.0, eyeH),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(999),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.18),
              blurRadius: widget.size * 0.02,
              offset: Offset(0, widget.size * 0.01),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: blinking
            ? const SizedBox.expand()
            : Stack(
                fit: StackFit.expand,
                children: [
                  Align(
                    child: Transform.translate(
                      offset: pupilOffset,
                      child: Container(
                        width: pupilSize,
                        height: pupilSize,
                        decoration: BoxDecoration(
                          color: pupilColor,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.25),
                              blurRadius: widget.size * 0.015,
                              offset: Offset(0, widget.size * 0.008),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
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
  const _Lips({
    required this.mood,
    required this.color,
    required this.progress,
    this.listenable,
  });

  final BotMood mood;
  final Color color;
  final double progress;
  final Listenable? listenable;

  @override
  Widget build(BuildContext context) {
    final paint = CustomPaint(
      painter: _LipsPainter(
        mood: mood,
        color: color,
        openT: mood == BotMood.shock ? progress : 0,
      ),
    );
    final listenable = this.listenable;
    if (listenable == null) return paint;
    return AnimatedBuilder(
      animation: listenable,
      builder: (context, _) => CustomPaint(
        painter: _LipsPainter(
          mood: mood,
          color: color,
          openT: mood == BotMood.shock
              ? (listenable as AnimationController).value
              : 0,
        ),
      ),
    );
  }
}

/// Mouth curves — closed for baseline moods; open oval only for [BotMood.shock].
class _LipsPainter extends CustomPainter {
  _LipsPainter({
    required this.mood,
    required this.color,
    required this.openT,
  });

  final BotMood mood;
  final Color color;
  final double openT;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = color.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.8, size.height * 0.16)
      ..strokeCap = StrokeCap.round;

    final fill = Paint()
      ..color = color.withValues(alpha: 0.55)
      ..style = PaintingStyle.fill;

    final leftX = size.width * 0.12;
    final rightX = size.width * 0.88;
    final midX = size.width * 0.5;

    switch (mood) {
      case BotMood.neutral:
        final path = Path()
          ..moveTo(leftX, size.height * 0.45)
          ..lineTo(rightX, size.height * 0.45);
        canvas.drawPath(path, stroke);
      case BotMood.happy:
        final path = Path()
          ..moveTo(leftX, size.height * 0.28)
          ..quadraticBezierTo(
            midX,
            size.height * 0.95,
            rightX,
            size.height * 0.28,
          );
        canvas.drawPath(path, stroke);
      case BotMood.sad:
        final path = Path()
          ..moveTo(leftX, size.height * 0.72)
          ..quadraticBezierTo(
            midX,
            size.height * 0.05,
            rightX,
            size.height * 0.72,
          );
        canvas.drawPath(path, stroke);
      case BotMood.concern:
        // Why: tight short flat line — wince / pain, not soft sadness.
        final inset = size.width * 0.22;
        final path = Path()
          ..moveTo(leftX + inset, size.height * 0.48)
          ..lineTo(rightX - inset, size.height * 0.48);
        canvas.drawPath(path, stroke);
      case BotMood.shock:
        // Why: lerp closed line → open oval for astonishment (not speech).
        final t = Curves.easeOut.transform(openT.clamp(0.0, 1.0));
        final center = Offset(midX, size.height * 0.52);
        final rx = size.width * (0.12 + 0.26 * t);
        final ry = size.height * (0.08 + 0.42 * t);
        final oval = Rect.fromCenter(center: center, width: rx * 2, height: ry * 2);
        if (t < 0.15) {
          final path = Path()
            ..moveTo(center.dx - rx, center.dy)
            ..lineTo(center.dx + rx, center.dy);
          canvas.drawPath(path, stroke);
        } else {
          canvas.drawOval(oval, fill);
          canvas.drawOval(oval, stroke);
        }
    }
  }

  @override
  bool shouldRepaint(covariant _LipsPainter oldDelegate) =>
      oldDelegate.mood != mood ||
      oldDelegate.color != color ||
      oldDelegate.openT != openT;
}
