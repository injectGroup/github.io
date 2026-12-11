import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:gudgide/features/journey/guided/guided_session.dart';

/// Compact path progress: stage label + node dots + thin ring fill.
class GuidedPathRing extends StatelessWidget {
  const GuidedPathRing({
    super.key,
    required this.progress,
    this.reduceMotion = false,
  });

  final GuidedPathProgress progress;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          progress.stageTitle,
          textAlign: TextAlign.center,
          style: textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
            color: scheme.onSurface,
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 36,
          child: CustomPaint(
            painter: _PathRingPainter(
              fraction: progress.fraction,
              completed: progress.completedNodes,
              total: progress.totalNodes,
              activeIndex: progress.activeIndex,
              track: scheme.outlineVariant.withValues(alpha: 0.45),
              fill: scheme.primary,
              active: scheme.tertiary,
              reduceMotion: reduceMotion,
            ),
            child: const SizedBox.expand(),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '${progress.completedNodes} of ${progress.totalNodes}',
          textAlign: TextAlign.center,
          style: textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _PathRingPainter extends CustomPainter {
  _PathRingPainter({
    required this.fraction,
    required this.completed,
    required this.total,
    required this.activeIndex,
    required this.track,
    required this.fill,
    required this.active,
    required this.reduceMotion,
  });

  final double fraction;
  final int completed;
  final int total;
  final int activeIndex;
  final Color track;
  final Color fill;
  final Color active;
  final bool reduceMotion;

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height / 2;
    final left = 16.0;
    final right = size.width - 16;
    final paintTrack = Paint()
      ..color = track
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(left, cy), Offset(right, cy), paintTrack);

    final paintFill = Paint()
      ..color = fill
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final endX = left + (right - left) * fraction.clamp(0.0, 1.0);
    if (endX > left) {
      canvas.drawLine(Offset(left, cy), Offset(endX, cy), paintFill);
    }

    final n = math.max(total, 1);
    for (var i = 0; i < n; i++) {
      final t = n == 1 ? 0.5 : i / (n - 1);
      final x = left + (right - left) * t;
      final isDone = i < completed;
      final isActive = i == activeIndex && !isDone;
      final r = isActive ? 6.5 : 5.0;
      final color = isDone
          ? fill
          : isActive
              ? active
              : track;
      canvas.drawCircle(
        Offset(x, cy),
        r,
        Paint()..color = color,
      );
      if (isDone) {
        canvas.drawCircle(
          Offset(x, cy),
          r * 0.35,
          Paint()..color = const Color(0xE6FFFFFF),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PathRingPainter old) =>
      old.fraction != fraction ||
      old.completed != completed ||
      old.total != total ||
      old.activeIndex != activeIndex ||
      old.track != track ||
      old.fill != fill ||
      old.active != active;
}
