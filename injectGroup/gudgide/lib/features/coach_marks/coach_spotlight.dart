import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/theme.dart';

/// Dimmed scrim with a rounded hole and gold accent ring around [hole].
class CoachSpotlightPainter extends CustomPainter {
  CoachSpotlightPainter({
    required this.hole,
    required this.scrimColor,
    required this.ringColor,
    required this.ringWidth,
    required this.pulse,
  });

  final Rect? hole;
  final Color scrimColor;
  final Color ringColor;
  final double ringWidth;

  /// 0–1 pulse for ring glow (ignored when reduced motion keeps pulse at 0).
  final double pulse;

  @override
  void paint(Canvas canvas, Size size) {
    final full = Path()..addRect(Offset.zero & size);
    if (hole == null || hole!.isEmpty) {
      canvas.drawPath(full, Paint()..color = scrimColor);
      return;
    }

    final rrect = RRect.fromRectAndRadius(
      hole!,
      Radius.circular(_cornerRadius(hole!)),
    );
    final cut = Path()..addRRect(rrect);
    final dimmed = Path.combine(PathOperation.difference, full, cut);
    canvas.drawPath(dimmed, Paint()..color = scrimColor);

    final glow = 0.35 + (pulse * 0.45);
    final ringPaint = Paint()
      ..color = ringColor.withValues(alpha: glow)
      ..style = PaintingStyle.stroke
      ..strokeWidth = ringWidth
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 1.5 + pulse * 2);
    canvas.drawRRect(rrect.inflate(ringWidth * 0.35), ringPaint);

    final crisp = Paint()
      ..color = ringColor.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawRRect(rrect.inflate(1), crisp);
  }

  static double _cornerRadius(Rect rect) {
    final m = rect.shortestSide;
    if (m < 48) return m * 0.28;
    return 16;
  }

  @override
  bool shouldRepaint(covariant CoachSpotlightPainter oldDelegate) {
    return oldDelegate.hole != hole ||
        oldDelegate.scrimColor != scrimColor ||
        oldDelegate.ringColor != ringColor ||
        oldDelegate.ringWidth != ringWidth ||
        oldDelegate.pulse != pulse;
  }
}

/// Animated spotlight layer (pulse + hole morph).
class CoachSpotlightLayer extends StatelessWidget {
  const CoachSpotlightLayer({
    super.key,
    required this.hole,
    required this.pulse,
  });

  final Rect? hole;
  final double pulse;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return CustomPaint(
      painter: CoachSpotlightPainter(
        hole: hole,
        scrimColor: scheme.scrim.withValues(alpha: 0.62),
        ringColor: GudGideColors.goldBright,
        ringWidth: 2.5,
        pulse: pulse,
      ),
      child: const SizedBox.expand(),
    );
  }
}
