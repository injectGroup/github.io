import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/services/reputation_scoring.dart';
import 'package:gudgide/widgets/app_icon.dart';

/// Outer frame shape for a Badge of honour (distinct per achievement).
///
/// Why: reference UIs use hexagon / diamond / medal variety so shelf medals
/// are recognisable without a huge PNG catalogue.
enum HonourBadgeShape {
  hexagon,
  diamond,
  circle,
  shield,
  roundedSquare,
}

/// Inner motif drawn above the face mark (brand clay when available).
enum HonourBadgeMotif {
  /// Stage / text mark only (no extra glyph).
  mark,
  rocket,
  passport,
  calendar,
  trophy,
  house,
  exam,
  percent,
  sparkle,
}

/// Clay-style sticker kit for one honour badge id.
class HonourBadgeVisual {
  const HonourBadgeVisual({
    required this.shape,
    required this.fillTop,
    required this.fillBottom,
    required this.rim,
    required this.accent,
    required this.motif,
    this.brandIcon,
    this.restTiltDegrees = -6,
  });

  final HonourBadgeShape shape;
  final Color fillTop;
  final Color fillBottom;

  /// Thick cream / light bevel outline (sticker extrusion).
  final Color rim;
  final Color accent;
  final HonourBadgeMotif motif;

  /// Optional pre-colored brand PNG composed inside the frame.
  final GudgideBrandIcon? brandIcon;

  /// Slight resting tilt so celebration / shelf art feels dimensional.
  final double restTiltDegrees;
}

final RegExp _stageCompleteVisual = RegExp(r'^Stage (\d+) complete$');

/// Resolve the 3D sticker kit for [badgeId] (shelf + known reputation ids).
HonourBadgeVisual honourBadgeVisual(String badgeId) {
  final id = badgeId.trim();
  final stage = _stageCompleteVisual.firstMatch(id);
  if (stage != null) {
    return _stageVisual(int.parse(stage.group(1)!));
  }

  switch (id) {
    case 'Trailblazer':
      return const HonourBadgeVisual(
        shape: HonourBadgeShape.hexagon,
        fillTop: Color(0xFF3F83A6),
        fillBottom: Color(0xFF003049),
        rim: Color(0xFFF6E0BB),
        accent: Color(0xFFC45C26),
        motif: HonourBadgeMotif.rocket,
        brandIcon: GudgideBrandIcon.macroLaunchpad,
        restTiltDegrees: -8,
      );
    case 'Visa Veteran':
      return const HonourBadgeVisual(
        shape: HonourBadgeShape.shield,
        fillTop: Color(0xFF4A6FA5),
        fillBottom: Color(0xFF1F3A5F),
        rim: Color(0xFFF6E0BB),
        accent: GudGideColors.goldBright,
        motif: HonourBadgeMotif.passport,
        brandIcon: GudgideBrandIcon.badgePassport,
        restTiltDegrees: 5,
      );
    case 'First 90 Days':
      return const HonourBadgeVisual(
        shape: HonourBadgeShape.roundedSquare,
        fillTop: Color(0xFF7FA882),
        fillBottom: Color(0xFF4C6545),
        rim: Color(0xFFF6E0BB),
        accent: Color(0xFFFCBF49),
        motif: HonourBadgeMotif.calendar,
        brandIcon: GudgideBrandIcon.badgeCalendar90,
        restTiltDegrees: -4,
      );
    case '1 Year on Journey':
      return const HonourBadgeVisual(
        shape: HonourBadgeShape.circle,
        fillTop: Color(0xFFE8B86D),
        fillBottom: Color(0xFF7B5800),
        rim: Color(0xFFFFF6E8),
        accent: Color(0xFFC45C26),
        motif: HonourBadgeMotif.trophy,
        brandIcon: GudgideBrandIcon.badgeSapling,
        restTiltDegrees: 7,
      );
    case 'housing_sage':
      return const HonourBadgeVisual(
        shape: HonourBadgeShape.hexagon,
        fillTop: Color(0xFFA8C4A0),
        fillBottom: Color(0xFF354632),
        rim: Color(0xFFF6E0BB),
        accent: GudGideColors.goldBright,
        motif: HonourBadgeMotif.house,
        brandIcon: GudgideBrandIcon.badgeHousingKey,
        restTiltDegrees: -5,
      );
    case 'nmc_exam_guide':
      return const HonourBadgeVisual(
        shape: HonourBadgeShape.diamond,
        fillTop: Color(0xFF9B8EC4),
        fillBottom: Color(0xFF3D3558),
        rim: Color(0xFFF6E0BB),
        accent: Color(0xFFE8B86D),
        motif: HonourBadgeMotif.exam,
        brandIcon: GudgideBrandIcon.badgeExam,
        restTiltDegrees: 6,
      );
    case 'top_5_contributor':
      return const HonourBadgeVisual(
        shape: HonourBadgeShape.circle,
        fillTop: Color(0xFFD4C4A8),
        fillBottom: Color(0xFF6C5C3F),
        rim: Color(0xFFFFF6E8),
        accent: GudGideColors.goldBright,
        motif: HonourBadgeMotif.percent,
        brandIcon: GudgideBrandIcon.aiSparkle,
        restTiltDegrees: -3,
      );
    case 'top_1_contributor':
      return const HonourBadgeVisual(
        shape: HonourBadgeShape.circle,
        fillTop: Color(0xFFF0D78C),
        fillBottom: Color(0xFFB48307),
        rim: Color(0xFFFFF6E8),
        accent: Color(0xFFC45C26),
        motif: HonourBadgeMotif.sparkle,
        brandIcon: GudgideBrandIcon.aiSparkle,
        restTiltDegrees: 4,
      );
    default:
      return HonourBadgeVisual(
        shape: HonourBadgeShape.circle,
        fillTop: GudGideColors.accentCream,
        fillBottom: GudGideColors.goldBright,
        rim: const Color(0xFFFFF6E8),
        accent: GudGideColors.primary,
        motif: HonourBadgeMotif.mark,
        brandIcon: GudgideBrandIcon.badgeMedal,
      );
  }
}

HonourBadgeVisual _stageVisual(int n) {
  switch (n) {
    case 1:
      return const HonourBadgeVisual(
        shape: HonourBadgeShape.hexagon,
        fillTop: Color(0xFF5B8FB9),
        fillBottom: Color(0xFF003049),
        rim: Color(0xFFF6E0BB),
        accent: Color(0xFFE8B86D),
        motif: HonourBadgeMotif.mark,
        brandIcon: GudgideBrandIcon.phasePrepare,
        restTiltDegrees: -7,
      );
    case 2:
      return const HonourBadgeVisual(
        shape: HonourBadgeShape.diamond,
        fillTop: Color(0xFFE8B86D),
        fillBottom: Color(0xFF7B5800),
        rim: Color(0xFFFFF6E8),
        accent: Color(0xFFC45C26),
        motif: HonourBadgeMotif.mark,
        brandIcon: GudgideBrandIcon.badgeCertificate,
        restTiltDegrees: 8,
      );
    case 3:
      return const HonourBadgeVisual(
        shape: HonourBadgeShape.circle,
        fillTop: Color(0xFF6BA3A7),
        fillBottom: Color(0xFF1F3A5F),
        rim: Color(0xFFF6E0BB),
        accent: Color(0xFFFCBF49),
        motif: HonourBadgeMotif.mark,
        brandIcon: GudgideBrandIcon.phaseTravel,
        restTiltDegrees: -5,
      );
    case 4:
      return const HonourBadgeVisual(
        shape: HonourBadgeShape.shield,
        fillTop: Color(0xFF9BB896),
        fillBottom: Color(0xFF4C6545),
        rim: Color(0xFFF6E0BB),
        accent: Color(0xFFE8B86D),
        motif: HonourBadgeMotif.mark,
        brandIcon: GudgideBrandIcon.phaseSettle,
        restTiltDegrees: 4,
      );
    case 5:
      return const HonourBadgeVisual(
        shape: HonourBadgeShape.hexagon,
        fillTop: Color(0xFF8B7EC8),
        fillBottom: Color(0xFF2F2A4A),
        rim: Color(0xFFF6E0BB),
        accent: Color(0xFFFCBF49),
        motif: HonourBadgeMotif.mark,
        brandIcon: GudgideBrandIcon.phaseThrive,
        restTiltDegrees: -6,
      );
    case 6:
      return const HonourBadgeVisual(
        shape: HonourBadgeShape.roundedSquare,
        fillTop: Color(0xFFD4A574),
        fillBottom: Color(0xFF6C5C3F),
        rim: Color(0xFFFFF6E8),
        accent: Color(0xFF2F6F4E),
        motif: HonourBadgeMotif.mark,
        brandIcon: GudgideBrandIcon.badgeFamily,
        restTiltDegrees: 5,
      );
    case 7:
    default:
      return const HonourBadgeVisual(
        shape: HonourBadgeShape.diamond,
        fillTop: Color(0xFFF0D78C),
        fillBottom: GudGideColors.primary,
        rim: Color(0xFFFFF6E8),
        accent: Color(0xFFC45C26),
        motif: HonourBadgeMotif.mark,
        brandIcon: GudgideBrandIcon.badgeWealthGrowth,
        restTiltDegrees: -8,
      );
  }
}

/// Renders a clay/sticker 3D honour badge for [badge].
class HonourBadgeArt extends StatelessWidget {
  const HonourBadgeArt({
    super.key,
    required this.badge,
    this.size = 88,
    this.applyRestTilt = true,
  });

  final BadgeDefinition badge;
  final double size;

  /// When false, celebration controls rotation itself.
  final bool applyRestTilt;

  @override
  Widget build(BuildContext context) {
    final visual = honourBadgeVisual(badge.id);
    final face = honourBadgeFace(badge.id);
    final child = SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          CustomPaint(
            size: Size.square(size),
            painter: _HonourBadgeFramePainter(visual: visual),
          ),
          if (visual.brandIcon != null)
            Padding(
              padding: EdgeInsets.only(bottom: size * 0.12),
              child: AppBrandIcon(
                visual.brandIcon!,
                size: size * 0.42,
                semanticLabel: face.semanticLabel,
              ),
            ),
          Align(
            alignment: visual.brandIcon != null
                ? const Alignment(0, 0.62)
                : Alignment.center,
            child: Text(
              face.mark,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: size *
                    (face.mark.length > 2
                        ? 0.16
                        : face.mark.length > 1
                            ? 0.22
                            : 0.28),
                fontWeight: FontWeight.w800,
                height: 1,
                letterSpacing: face.mark.length > 1 ? -0.5 : 0,
                color: Colors.white,
                shadows: const [
                  Shadow(
                    color: Color(0x66000000),
                    blurRadius: 4,
                    offset: Offset(0, 1),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    if (!applyRestTilt || visual.restTiltDegrees == 0) return child;
    return Transform.rotate(
      angle: visual.restTiltDegrees * math.pi / 180,
      child: child,
    );
  }
}

class _HonourBadgeFramePainter extends CustomPainter {
  _HonourBadgeFramePainter({required this.visual});

  final HonourBadgeVisual visual;

  @override
  void paint(Canvas canvas, Size size) {
    final inset = size.shortestSide * 0.06;
    final rimW = size.shortestSide * 0.07;
    final bounds = Rect.fromLTWH(
      inset,
      inset,
      size.width - inset * 2,
      size.height - inset * 2,
    );
    final path = _shapePath(visual.shape, bounds);

    // Soft plate shadow (physical sticker depth).
    canvas.drawPath(
      path.shift(Offset(size.width * 0.04, size.height * 0.06)),
      Paint()
        ..color = const Color(0x55000000)
        ..maskFilter =
            MaskFilter.blur(BlurStyle.normal, size.shortestSide * 0.06),
    );

    // Thick cream rim.
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.fill
        ..color = visual.rim,
    );

    final inner = bounds.deflate(rimW * 0.72);
    final innerPath = _shapePath(visual.shape, inner);
    final fill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [visual.fillTop, visual.fillBottom],
      ).createShader(inner);

    canvas.drawPath(innerPath, fill);

    // Top highlight for clay volume.
    final highlight = Path()
      ..addOval(
        Rect.fromCenter(
          center: Offset(inner.center.dx, inner.top + inner.height * 0.28),
          width: inner.width * 0.55,
          height: inner.height * 0.28,
        ),
      );
    canvas.save();
    canvas.clipPath(innerPath);
    canvas.drawPath(
      highlight,
      Paint()..color = Colors.white.withValues(alpha: 0.28),
    );
    // Accent spark on rim edge.
    canvas.drawCircle(
      Offset(inner.right - inner.width * 0.18, inner.top + inner.height * 0.22),
      inner.shortestSide * 0.06,
      Paint()..color = visual.accent.withValues(alpha: 0.85),
    );
    canvas.restore();

    // Subtle inner stroke.
    canvas.drawPath(
      innerPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, rimW * 0.18)
        ..color = Colors.black.withValues(alpha: 0.12),
    );
  }

  @override
  bool shouldRepaint(covariant _HonourBadgeFramePainter oldDelegate) =>
      oldDelegate.visual != visual;
}

Path _shapePath(HonourBadgeShape shape, Rect bounds) {
  switch (shape) {
    case HonourBadgeShape.circle:
      return Path()..addOval(bounds);
    case HonourBadgeShape.roundedSquare:
      return Path()
        ..addRRect(
          RRect.fromRectAndRadius(
            bounds,
            Radius.circular(bounds.shortestSide * 0.22),
          ),
        );
    case HonourBadgeShape.diamond:
      final cx = bounds.center.dx;
      final cy = bounds.center.dy;
      final w = bounds.width * 0.48;
      final h = bounds.height * 0.48;
      final r = bounds.shortestSide * 0.08;
      return _roundedPolygon(
        [
          Offset(cx, cy - h),
          Offset(cx + w, cy),
          Offset(cx, cy + h),
          Offset(cx - w, cy),
        ],
        r,
      );
    case HonourBadgeShape.hexagon:
      final cx = bounds.center.dx;
      final cy = bounds.center.dy;
      final rx = bounds.width * 0.48;
      final ry = bounds.height * 0.48;
      final points = <Offset>[
        for (var i = 0; i < 6; i++)
          Offset(
            cx + rx * math.cos(-math.pi / 2 + i * math.pi / 3),
            cy + ry * math.sin(-math.pi / 2 + i * math.pi / 3),
          ),
      ];
      return _roundedPolygon(points, bounds.shortestSide * 0.08);
    case HonourBadgeShape.shield:
      final w = bounds.width;
      final h = bounds.height;
      final left = bounds.left;
      final top = bounds.top;
      return Path()
        ..moveTo(left + w * 0.5, top)
        ..lineTo(left + w * 0.92, top + h * 0.14)
        ..lineTo(left + w * 0.92, top + h * 0.52)
        ..cubicTo(
          left + w * 0.92,
          top + h * 0.78,
          left + w * 0.72,
          top + h * 0.92,
          left + w * 0.5,
          top + h,
        )
        ..cubicTo(
          left + w * 0.28,
          top + h * 0.92,
          left + w * 0.08,
          top + h * 0.78,
          left + w * 0.08,
          top + h * 0.52,
        )
        ..lineTo(left + w * 0.08, top + h * 0.14)
        ..close();
  }
}

Path _roundedPolygon(List<Offset> points, double radius) {
  if (points.length < 3) {
    return Path()..addPolygon(points, true);
  }
  final path = Path();
  for (var i = 0; i < points.length; i++) {
    final prev = points[(i - 1 + points.length) % points.length];
    final curr = points[i];
    final next = points[(i + 1) % points.length];
    final toPrev = prev - curr;
    final toNext = next - curr;
    final lenPrev = toPrev.distance;
    final lenNext = toNext.distance;
    if (lenPrev == 0 || lenNext == 0) continue;
    final r = math.min(radius, math.min(lenPrev, lenNext) / 2);
    final p1 = curr + toPrev * (r / lenPrev);
    final p2 = curr + toNext * (r / lenNext);
    if (i == 0) {
      path.moveTo(p1.dx, p1.dy);
    } else {
      path.lineTo(p1.dx, p1.dy);
    }
    path.quadraticBezierTo(curr.dx, curr.dy, p2.dx, p2.dy);
  }
  path.close();
  return path;
}
