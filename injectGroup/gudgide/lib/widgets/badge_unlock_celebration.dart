import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/services/reputation_scoring.dart';
import 'package:gudgide/widgets/honour_badge_tile.dart';
import 'package:gudgide/widgets/honour_badge_visual.dart';

/// Stage-win / badge-earned hero: spring pop, tilt, geometric confetti.
///
/// Why: the reference unlock shows a large tilted 3D badge with a side-burst
/// confetti rain — snackbar / static medal underplays the milestone.
class BadgeUnlockCelebration extends StatefulWidget {
  const BadgeUnlockCelebration({
    super.key,
    required this.badge,
    this.size = 168,
    this.play = true,
  });

  final BadgeDefinition badge;
  final double size;

  /// When false, renders the resting badge with no motion (tests / reduce-motion).
  final bool play;

  @override
  State<BadgeUnlockCelebration> createState() => _BadgeUnlockCelebrationState();
}

class _BadgeUnlockCelebrationState extends State<BadgeUnlockCelebration>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _scale;
  late final Animation<double> _tilt;
  late final Animation<double> _confetti;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _scale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 0.35, end: 1.12)
            .chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 55,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.12, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 45,
      ),
    ]).animate(_ctrl);
    final rest = honourBadgeVisual(widget.badge.id).restTiltDegrees;
    _tilt = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: rest - 18, end: rest + 10)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 50,
      ),
      TweenSequenceItem(
        tween: Tween(begin: rest + 10, end: rest)
            .chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 50,
      ),
    ]).animate(_ctrl);
    _confetti = CurvedAnimation(
      parent: _ctrl,
      curve: const Interval(0.08, 1.0, curve: Curves.easeOut),
    );
    if (widget.play) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _ctrl.forward(from: 0);
      });
    } else {
      _ctrl.value = 1;
    }
  }

  @override
  void didUpdateWidget(covariant BadgeUnlockCelebration oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.play && !oldWidget.play) {
      _ctrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion || !widget.play) {
      return HonourBadgeTile(
        badge: widget.badge,
        size: widget.size,
      );
    }

    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, child) {
        final t = _confetti.value;
        return SizedBox(
          width: widget.size * 1.45,
          height: widget.size * 1.45,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: BadgeUnlockConfettiPainter(t),
                ),
              ),
              Transform.rotate(
                angle: _tilt.value * math.pi / 180,
                child: Transform.scale(
                  scale: _scale.value,
                  child: child,
                ),
              ),
            ],
          ),
        );
      },
      child: HonourBadgeTile(
        badge: widget.badge,
        size: widget.size,
        applyRestTilt: false,
      ),
    );
  }
}

/// Geometric confetti burst (sides → center/up) — no third-party package.
class BadgeUnlockConfettiPainter extends CustomPainter {
  BadgeUnlockConfettiPainter(this.t);

  final double t;

  static const _colors = <Color>[
    Color(0xFFE8B86D),
    Color(0xFF2F6F4E),
    Color(0xFF3F83A6),
    Color(0xFFC45C26),
    Color(0xFFFCBF49),
    Color(0xFF9B8EC4),
    GudGideColors.accentCream,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0) return;
    final paint = Paint()..style = PaintingStyle.fill;
    final cx = size.width / 2;
    final cy = size.height * 0.55;
    final alpha = (1.0 - t).clamp(0.0, 1.0);

    for (var i = 0; i < 36; i++) {
      final side = i.isEven ? -1.0 : 1.0;
      final seed = i * 17.13;
      final angle = side * (0.35 + (seed % 7) * 0.08) + (i % 5) * 0.05;
      final dist = size.shortestSide * (0.15 + t * (0.55 + (i % 4) * 0.06));
      final x = cx + math.cos(angle) * dist * side.abs() * side +
          math.sin(seed) * 8;
      final y = cy - math.sin(angle.abs()) * dist * 0.85 - t * size.height * 0.12;
      paint.color = _colors[i % _colors.length].withValues(alpha: alpha);

      final kind = i % 3;
      final s = 3.0 + (i % 4);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(t * 4 + seed);
      if (kind == 0) {
        canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: s, height: s * 1.6), paint);
      } else if (kind == 1) {
        canvas.drawCircle(Offset.zero, s * 0.55, paint);
      } else {
        final path = Path()
          ..moveTo(0, -s)
          ..lineTo(s * 0.7, s * 0.6)
          ..lineTo(-s * 0.7, s * 0.6)
          ..close();
        canvas.drawPath(path, paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant BadgeUnlockConfettiPainter oldDelegate) =>
      oldDelegate.t != t;
}
