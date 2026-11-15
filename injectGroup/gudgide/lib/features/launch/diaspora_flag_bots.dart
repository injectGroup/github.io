import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Traditional hat silhouette drawn above a flag-coloured cube bot.
enum DiasporaHat {
  fila,
  turban,
  alpine,
  coppola,
  conical,
  topi,
  beret,
  kofia,
  kenteKufi,
  rastacap,
  toque,
  carnival,
  akubra,
  huszar,
  karakul,
  folkCap,
  flatCap,
  salakot,
  fedora,
  koofiyad,
  fez,
  cowboy,
}

/// One UK-facing diaspora community shown as a tiny 3D cube + hat.
class DiasporaFlagBotSpec {
  const DiasporaFlagBotSpec({
    required this.id,
    required this.label,
    required this.colors,
    required this.hat,
    this.hatAccent,
  });

  final String id;
  final String label;
  final List<Color> colors;
  final DiasporaHat hat;
  final Color? hatAccent;

  Color get mid => colors[colors.length ~/ 2];
  Color get highlight => Color.lerp(colors.first, Colors.white, 0.35)!;
  Color get shade => Color.lerp(colors.last, Colors.black, 0.28)!;
  Color get rim => Color.lerp(colors.last, Colors.black, 0.45)!;
}

/// Nigeria first (case study), then listed communities, then other major UK diasporas.
const List<DiasporaFlagBotSpec> kUkDiasporaFlagBots = [
  // Initial focus
  DiasporaFlagBotSpec(
    id: 'ng',
    label: 'Nigeria',
    colors: [Color(0xFF008751), Color(0xFFFFFFFF), Color(0xFF008751)],
    hat: DiasporaHat.fila,
    hatAccent: Color(0xFFD4A017),
  ),
  // User-listed expansion set
  DiasporaFlagBotSpec(
    id: 'in',
    label: 'India',
    colors: [Color(0xFFFF9933), Color(0xFFFFFFFF), Color(0xFF138808)],
    hat: DiasporaHat.turban,
    hatAccent: Color(0xFF000080),
  ),
  DiasporaFlagBotSpec(
    id: 'de',
    label: 'Germany',
    colors: [Color(0xFF000000), Color(0xFFDD0000), Color(0xFFFFCE00)],
    hat: DiasporaHat.alpine,
    hatAccent: Color(0xFF1B5E20),
  ),
  DiasporaFlagBotSpec(
    id: 'it',
    label: 'Italy',
    colors: [Color(0xFF009246), Color(0xFFFFFFFF), Color(0xFFCE2B37)],
    hat: DiasporaHat.coppola,
    hatAccent: Color(0xFF5D4037),
  ),
  DiasporaFlagBotSpec(
    id: 'cn',
    label: 'China',
    colors: [Color(0xFFDE2910), Color(0xFFFFDE00)],
    hat: DiasporaHat.conical,
    hatAccent: Color(0xFF6D4C41),
  ),
  DiasporaFlagBotSpec(
    id: 'bd',
    label: 'Bangladesh',
    colors: [Color(0xFF006A4E), Color(0xFFF42A41)],
    hat: DiasporaHat.topi,
    hatAccent: Color(0xFFE8EAF6),
  ),
  DiasporaFlagBotSpec(
    id: 'fr',
    label: 'France',
    colors: [Color(0xFF0055A4), Color(0xFFFFFFFF), Color(0xFFEF4135)],
    hat: DiasporaHat.beret,
    hatAccent: Color(0xFF1A237E),
  ),
  DiasporaFlagBotSpec(
    id: 'ke',
    label: 'Kenya',
    colors: [
      Color(0xFF000000),
      Color(0xFFBB0000),
      Color(0xFF006600),
      Color(0xFFFFFFFF),
    ],
    hat: DiasporaHat.kofia,
    hatAccent: Color(0xFFC62828),
  ),
  DiasporaFlagBotSpec(
    id: 'gh',
    label: 'Ghana',
    colors: [Color(0xFFCE1126), Color(0xFFFCD116), Color(0xFF006B3F)],
    hat: DiasporaHat.kenteKufi,
    hatAccent: Color(0xFF000000),
  ),
  DiasporaFlagBotSpec(
    id: 'jm',
    label: 'Jamaica',
    colors: [Color(0xFF000000), Color(0xFFCED100), Color(0xFF009B3A)],
    hat: DiasporaHat.rastacap,
    hatAccent: Color(0xFFC62828),
  ),
  DiasporaFlagBotSpec(
    id: 'ca',
    label: 'Canada',
    colors: [Color(0xFFFF0000), Color(0xFFFFFFFF), Color(0xFFFF0000)],
    hat: DiasporaHat.toque,
    hatAccent: Color(0xFFB71C1C),
  ),
  DiasporaFlagBotSpec(
    id: 'br',
    label: 'Brazil',
    colors: [Color(0xFF009C3B), Color(0xFFFFDF00), Color(0xFF002776)],
    hat: DiasporaHat.carnival,
    hatAccent: Color(0xFFE91E63),
  ),
  DiasporaFlagBotSpec(
    id: 'au',
    label: 'Australia',
    colors: [Color(0xFF00008B), Color(0xFFFFFFFF), Color(0xFFFF0000)],
    hat: DiasporaHat.akubra,
    hatAccent: Color(0xFF5D4037),
  ),
  DiasporaFlagBotSpec(
    id: 'hu',
    label: 'Hungary',
    colors: [Color(0xFFCE2939), Color(0xFFFFFFFF), Color(0xFF477050)],
    hat: DiasporaHat.huszar,
    hatAccent: Color(0xFFC9A227),
  ),
  // Additional major UK diaspora communities
  DiasporaFlagBotSpec(
    id: 'pk',
    label: 'Pakistan',
    colors: [Color(0xFF01411C), Color(0xFFFFFFFF)],
    hat: DiasporaHat.karakul,
    hatAccent: Color(0xFF263238),
  ),
  DiasporaFlagBotSpec(
    id: 'pl',
    label: 'Poland',
    colors: [Color(0xFFFFFFFF), Color(0xFFDC143C)],
    hat: DiasporaHat.folkCap,
    hatAccent: Color(0xFFB71C1C),
  ),
  DiasporaFlagBotSpec(
    id: 'ro',
    label: 'Romania',
    colors: [Color(0xFF002B7F), Color(0xFFFCD116), Color(0xFFCE1126)],
    hat: DiasporaHat.folkCap,
    hatAccent: Color(0xFF5D4037),
  ),
  DiasporaFlagBotSpec(
    id: 'ie',
    label: 'Ireland',
    colors: [Color(0xFF169B62), Color(0xFFFFFFFF), Color(0xFFFF883E)],
    hat: DiasporaHat.flatCap,
    hatAccent: Color(0xFF4E342E),
  ),
  DiasporaFlagBotSpec(
    id: 'ph',
    label: 'Philippines',
    colors: [Color(0xFF0038A8), Color(0xFFCE1126), Color(0xFFFCD116)],
    hat: DiasporaHat.salakot,
    hatAccent: Color(0xFFC9A227),
  ),
  DiasporaFlagBotSpec(
    id: 'pt',
    label: 'Portugal',
    colors: [Color(0xFF006600), Color(0xFFFF0000)],
    hat: DiasporaHat.flatCap,
    hatAccent: Color(0xFF3E2723),
  ),
  DiasporaFlagBotSpec(
    id: 'es',
    label: 'Spain',
    colors: [Color(0xFFAA151B), Color(0xFFF1BF00), Color(0xFFAA151B)],
    hat: DiasporaHat.fedora,
    hatAccent: Color(0xFF3E2723),
  ),
  DiasporaFlagBotSpec(
    id: 'so',
    label: 'Somalia',
    colors: [Color(0xFF4189DD), Color(0xFFFFFFFF)],
    hat: DiasporaHat.koofiyad,
    hatAccent: Color(0xFFE8EAF6),
  ),
  DiasporaFlagBotSpec(
    id: 'zw',
    label: 'Zimbabwe',
    colors: [
      Color(0xFF006400),
      Color(0xFFFFD200),
      Color(0xFFD40000),
      Color(0xFF000000),
    ],
    hat: DiasporaHat.fedora,
    hatAccent: Color(0xFFC9A227),
  ),
  DiasporaFlagBotSpec(
    id: 'za',
    label: 'South Africa',
    colors: [
      Color(0xFF007A4D),
      Color(0xFFFFB612),
      Color(0xFFDE3831),
      Color(0xFF002395),
    ],
    hat: DiasporaHat.kenteKufi,
    hatAccent: Color(0xFF000000),
  ),
  DiasporaFlagBotSpec(
    id: 'tr',
    label: 'Turkey',
    colors: [Color(0xFFE30A17), Color(0xFFFFFFFF)],
    hat: DiasporaHat.fez,
    hatAccent: Color(0xFFB71C1C),
  ),
  DiasporaFlagBotSpec(
    id: 'lt',
    label: 'Lithuania',
    colors: [Color(0xFFFDB913), Color(0xFF006A44), Color(0xFFC1272D)],
    hat: DiasporaHat.folkCap,
    hatAccent: Color(0xFF5D4037),
  ),
  DiasporaFlagBotSpec(
    id: 'lk',
    label: 'Sri Lanka',
    colors: [Color(0xFFFFB700), Color(0xFF005640), Color(0xFF8D153A)],
    hat: DiasporaHat.topi,
    hatAccent: Color(0xFFFFF8E1),
  ),
  DiasporaFlagBotSpec(
    id: 'ug',
    label: 'Uganda',
    colors: [Color(0xFF000000), Color(0xFFFCDC04), Color(0xFFD90000)],
    hat: DiasporaHat.kofia,
    hatAccent: Color(0xFFFFC107),
  ),
  DiasporaFlagBotSpec(
    id: 'np',
    label: 'Nepal',
    colors: [Color(0xFFDC143C), Color(0xFF003893)],
    hat: DiasporaHat.topi,
    hatAccent: Color(0xFFFFFDE7),
  ),
  DiasporaFlagBotSpec(
    id: 'us',
    label: 'USA',
    colors: [Color(0xFFB22234), Color(0xFFFFFFFF), Color(0xFF3C3B6E)],
    hat: DiasporaHat.cowboy,
    hatAccent: Color(0xFF5D4037),
  ),
];

/// Dense cascade of small flag bots that pop until the lower launch area is full.
class DiasporaBotCascade extends StatefulWidget {
  const DiasporaBotCascade({
    super.key,
    this.bots = kUkDiasporaFlagBots,
    this.botSize = 34,
    this.gap = 6,
  });

  final List<DiasporaFlagBotSpec> bots;
  final double botSize;
  final double gap;

  @override
  State<DiasporaBotCascade> createState() => _DiasporaBotCascadeState();
}

class _DiasporaBotCascadeState extends State<DiasporaBotCascade> {
  Timer? _popTimer;
  int _visibleCount = 0;
  int _capacity = 0;
  int _cols = 1;
  bool _reduceMotion = false;

  @override
  void dispose() {
    _popTimer?.cancel();
    super.dispose();
  }

  void _syncCapacity(int cols, int rows) {
    final next = math.max(0, cols * rows);
    if (next == _capacity && cols == _cols) return;
    setState(() {
      _capacity = next;
      _cols = cols;
      if (next == 0) {
        _visibleCount = 0;
      } else if (_reduceMotion) {
        _visibleCount = next;
      } else if (_visibleCount > next) {
        _visibleCount = next;
      }
    });
    _popTimer?.cancel();
    if (!_reduceMotion && _visibleCount < _capacity) {
      _scheduleNextPop();
    }
  }

  void _scheduleNextPop() {
    _popTimer?.cancel();
    if (!mounted || _visibleCount >= _capacity) return;
    _popTimer = Timer(const Duration(milliseconds: 95), () {
      if (!mounted) return;
      setState(() => _visibleCount = math.min(_visibleCount + 1, _capacity));
      if (_visibleCount < _capacity) {
        _scheduleNextPop();
      }
    });
  }

  DiasporaFlagBotSpec _specForIndex(int index) {
    return widget.bots[index % widget.bots.length];
  }

  /// Stable sub-pixel offset from index so rebuilds do not shuffle bots.
  Offset _jitterFor(int index) {
    final x = (((index * 37) % 11) - 5) * 0.28;
    final y = (((index * 53) % 9) - 4) * 0.28;
    return Offset(x, y);
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    _reduceMotion = reduceMotion;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;
        if (width <= 0 || height <= 0) {
          return const SizedBox.shrink();
        }

        final cell = widget.botSize + widget.gap;
        final cols = math.max(1, (width / cell).floor());
        final rows = math.max(1, (height / cell).floor());
        final planned = cols * rows;
        if (planned != _capacity || cols != _cols) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            _syncCapacity(cols, rows);
          });
        }

        final count = reduceMotion ? planned : _visibleCount;
        final children = <Widget>[];
        for (var i = 0; i < count; i++) {
          final col = i % cols;
          final row = i ~/ cols;
          final left = col * cell + (width - cols * cell) / 2 + widget.gap / 2;
          final top = row * cell + widget.gap / 2;
          final jitter = _jitterFor(i);
          children.add(
            Positioned(
              left: left + jitter.dx,
              top: top + jitter.dy,
              width: widget.botSize,
              height: widget.botSize,
              child: _PopIn(
                key: ValueKey('diaspora-bot-$i'),
                animate: !reduceMotion,
                child: _FlagCubeBot(
                  spec: _specForIndex(i),
                  size: widget.botSize,
                ),
              ),
            ),
          );
        }

        return Semantics(
          label: 'Diaspora communities represented as flag-coloured AI guides',
          child: Stack(clipBehavior: Clip.hardEdge, children: children),
        );
      },
    );
  }
}

class _PopIn extends StatefulWidget {
  const _PopIn({super.key, required this.child, required this.animate});

  final Widget child;
  final bool animate;

  @override
  State<_PopIn> createState() => _PopInState();
}

class _PopInState extends State<_PopIn> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    if (widget.animate) {
      _controller.forward();
    } else {
      _controller.value = 1;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutBack,
    );
    return FadeTransition(
      opacity: curved,
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.35, end: 1).animate(curved),
        child: widget.child,
      ),
    );
  }
}

class _FlagCubeBot extends StatelessWidget {
  const _FlagCubeBot({required this.spec, required this.size});

  final DiasporaFlagBotSpec spec;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: spec.label,
      child: CustomPaint(
        size: Size.square(size),
        painter: _FlagCubeBotPainter(spec: spec),
      ),
    );
  }
}

class _FlagCubeBotPainter extends CustomPainter {
  _FlagCubeBotPainter({required this.spec});

  final DiasporaFlagBotSpec spec;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final bodyRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(s * 0.08, s * 0.22, s * 0.84, s * 0.72),
      Radius.circular(s * 0.28),
    );

    final shadow = Paint()
      ..color = Colors.black.withValues(alpha: 0.18)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.06);
    canvas.drawRRect(bodyRect.shift(Offset(0, s * 0.04)), shadow);

    final bodyPaint = Paint()
      ..shader = LinearGradient(
        begin: const Alignment(-0.9, -1),
        end: const Alignment(0.8, 1),
        colors: [
          spec.highlight,
          spec.mid,
          spec.shade,
        ],
      ).createShader(bodyRect.outerRect);
    canvas.drawRRect(bodyRect, bodyPaint);

    // Flag stripes across the glossy shell.
    final stripeCount = math.max(2, spec.colors.length);
    final stripeH = bodyRect.height / stripeCount;
    canvas.save();
    canvas.clipRRect(bodyRect);
    for (var i = 0; i < stripeCount; i++) {
      final color = spec.colors[i % spec.colors.length]
          .withValues(alpha: 0.55);
      canvas.drawRect(
        Rect.fromLTWH(
          bodyRect.left,
          bodyRect.top + i * stripeH,
          bodyRect.width,
          stripeH + 0.5,
        ),
        Paint()..color = color,
      );
    }
    // Specular sheen
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          bodyRect.left + s * 0.06,
          bodyRect.top + s * 0.04,
          bodyRect.width * 0.7,
          bodyRect.height * 0.28,
        ),
        Radius.circular(s * 0.2),
      ),
      Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.white.withValues(alpha: 0.55),
            Colors.white.withValues(alpha: 0),
          ],
        ).createShader(bodyRect.outerRect),
    );
    canvas.restore();

    // Eyes
    final eyeY = bodyRect.top + bodyRect.height * 0.34;
    final eyeW = s * 0.18;
    final eyeH = s * 0.14;
    final pupil = Paint()..color = const Color(0xFF1A1208);
    for (final dx in [-0.18, 0.18]) {
      final cx = bodyRect.center.dx + s * dx;
      final eye = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, eyeY), width: eyeW, height: eyeH),
        Radius.circular(eyeH),
      );
      canvas.drawRRect(eye, Paint()..color = Colors.white);
      canvas.drawCircle(Offset(cx, eyeY + s * 0.01), s * 0.045, pupil);
    }

    _paintHat(canvas, size, bodyRect);
  }

  void _paintHat(Canvas canvas, Size size, RRect body) {
    final s = size.shortestSide;
    final accent = spec.hatAccent ?? spec.shade;
    final paint = Paint()..color = accent;
    final top = body.top;

    switch (spec.hat) {
      case DiasporaHat.fila:
      case DiasporaHat.kenteKufi:
      case DiasporaHat.kofia:
      case DiasporaHat.koofiyad:
      case DiasporaHat.topi:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(body.center.dx, top - s * 0.02),
              width: s * 0.62,
              height: s * 0.22,
            ),
            Radius.circular(s * 0.08),
          ),
          paint,
        );
        if (spec.hat == DiasporaHat.kenteKufi) {
          canvas.drawRect(
            Rect.fromLTWH(
              body.center.dx - s * 0.28,
              top - s * 0.08,
              s * 0.56,
              s * 0.05,
            ),
            Paint()..color = const Color(0xFFFCD116),
          );
        }
        break;
      case DiasporaHat.turban:
        final path = Path()
          ..moveTo(body.center.dx - s * 0.38, top + s * 0.02)
          ..quadraticBezierTo(
            body.center.dx,
            top - s * 0.28,
            body.center.dx + s * 0.38,
            top + s * 0.02,
          )
          ..close();
        canvas.drawPath(path, paint);
        break;
      case DiasporaHat.alpine:
      case DiasporaHat.fedora:
      case DiasporaHat.akubra:
      case DiasporaHat.cowboy:
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(body.center.dx, top + s * 0.02),
            width: s * 0.9,
            height: s * 0.14,
          ),
          paint,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(body.center.dx, top - s * 0.06),
              width: s * 0.42,
              height: s * 0.18,
            ),
            Radius.circular(s * 0.06),
          ),
          Paint()..color = Color.lerp(accent, Colors.black, 0.15)!,
        );
        break;
      case DiasporaHat.coppola:
      case DiasporaHat.flatCap:
      case DiasporaHat.folkCap:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              body.center.dx - s * 0.34,
              top - s * 0.08,
              s * 0.68,
              s * 0.16,
            ),
            Radius.circular(s * 0.05),
          ),
          paint,
        );
        canvas.drawOval(
          Rect.fromLTWH(
            body.center.dx - s * 0.1,
            top + s * 0.02,
            s * 0.42,
            s * 0.08,
          ),
          Paint()..color = Color.lerp(accent, Colors.black, 0.2)!,
        );
        break;
      case DiasporaHat.conical:
      case DiasporaHat.salakot:
        final cone = Path()
          ..moveTo(body.center.dx, top - s * 0.22)
          ..lineTo(body.center.dx + s * 0.42, top + s * 0.04)
          ..lineTo(body.center.dx - s * 0.42, top + s * 0.04)
          ..close();
        canvas.drawPath(cone, paint);
        break;
      case DiasporaHat.beret:
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(body.center.dx - s * 0.04, top - s * 0.02),
            width: s * 0.7,
            height: s * 0.28,
          ),
          paint,
        );
        canvas.drawCircle(
          Offset(body.center.dx + s * 0.18, top - s * 0.1),
          s * 0.035,
          Paint()..color = Color.lerp(accent, Colors.white, 0.25)!,
        );
        break;
      case DiasporaHat.rastacap:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(body.center.dx, top - s * 0.04),
              width: s * 0.58,
              height: s * 0.26,
            ),
            Radius.circular(s * 0.12),
          ),
          paint,
        );
        for (final dx in [-0.16, 0.0, 0.16]) {
          canvas.drawCircle(
            Offset(body.center.dx + s * dx, top - s * 0.14),
            s * 0.05,
            Paint()..color = const Color(0xFFF9A825),
          );
        }
        break;
      case DiasporaHat.toque:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(body.center.dx, top - s * 0.08),
              width: s * 0.55,
              height: s * 0.28,
            ),
            Radius.circular(s * 0.12),
          ),
          paint,
        );
        canvas.drawCircle(
          Offset(body.center.dx, top - s * 0.2),
          s * 0.07,
          Paint()..color = Colors.white,
        );
        break;
      case DiasporaHat.carnival:
        final crown = Path()
          ..moveTo(body.center.dx, top - s * 0.28)
          ..lineTo(body.center.dx + s * 0.28, top + s * 0.02)
          ..lineTo(body.center.dx - s * 0.28, top + s * 0.02)
          ..close();
        canvas.drawPath(crown, paint);
        canvas.drawCircle(
          Offset(body.center.dx, top - s * 0.18),
          s * 0.06,
          Paint()..color = const Color(0xFFFFD700),
        );
        break;
      case DiasporaHat.huszar:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(body.center.dx, top - s * 0.06),
              width: s * 0.5,
              height: s * 0.2,
            ),
            Radius.circular(s * 0.05),
          ),
          paint,
        );
        canvas.drawRect(
          Rect.fromLTWH(
            body.center.dx + s * 0.18,
            top - s * 0.22,
            s * 0.06,
            s * 0.2,
          ),
          Paint()..color = const Color(0xFFC9A227),
        );
        break;
      case DiasporaHat.karakul:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(body.center.dx, top - s * 0.02),
              width: s * 0.58,
              height: s * 0.24,
            ),
            Radius.circular(s * 0.1),
          ),
          paint,
        );
        break;
      case DiasporaHat.fez:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(body.center.dx, top - s * 0.08),
              width: s * 0.4,
              height: s * 0.26,
            ),
            Radius.circular(s * 0.04),
          ),
          paint,
        );
        canvas.drawLine(
          Offset(body.center.dx + s * 0.08, top - s * 0.2),
          Offset(body.center.dx + s * 0.22, top - s * 0.02),
          Paint()
            ..color = Colors.black87
            ..strokeWidth = s * 0.03
            ..strokeCap = StrokeCap.round,
        );
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _FlagCubeBotPainter oldDelegate) {
    return oldDelegate.spec.id != spec.id;
  }
}
