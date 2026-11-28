import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/adaptive/adaptive.dart';
import 'package:gudgide/core/app_haptics.dart';
import 'package:gudgide/features/workspace/passport/digital_passport_models.dart';
import 'package:gudgide/features/workspace/passport/digital_passport_sample.dart';

/// Passport page aspect (ID-1 style ≈ 88×125 mm).
const double _kPassportAspect = 88 / 125;

/// Perspective factor matching CSS `perspective` on flip-book demos.
/// Why: Flutter Matrix4 uses the opposite perspective sign from CSS for a
/// leaf that lifts toward the camera (outward); positive values fold inward.
const double _kPerspective = 0.0012;

/// CSS-book-style 3D passport flipper.
///
/// Leaves open **outward** around the spine (`rotateY` 0 → −π).
/// - **Portrait (vertical):** one full-height page (room on the left to swing).
/// - **Landscape (horizontal):** two-page open spread (chrome can hide).
/// Foldables with a vertical hinge keep the two-page passport spread.
class DigitalPassportFlipBook extends StatefulWidget {
  const DigitalPassportFlipBook({
    super.key,
    required this.book,
    this.initialIndex = 0,
    this.immersive = false,
    this.onPageChanged,
  });

  final DigitalPassportBook book;
  final int initialIndex;

  /// Landscape fullscreen: zero chrome padding / hide spread caption.
  final bool immersive;
  final ValueChanged<int>? onPageChanged;

  /// Book-style foldable / wide aspect → two pages. Compact portrait → one page.
  ///
  /// Why: Duo / foldables can report portrait orientation while the window is
  /// wide; prefer [AdaptiveWindow] size + hinge over orientation alone.
  static bool useTwoPageSpread(BuildContext context) {
    final window = AdaptiveWindow.of(context);
    if (window.folding.hasSeparatingVerticalHinge || window.folding.isBook) {
      return true;
    }
    return window.isLandscapeAspect;
  }

  /// Hide Pages|Flip menu in landscape so the open two-page book can use space.
  static bool hideFlipChrome(BuildContext context) => useTwoPageSpread(context);

  @override
  State<DigitalPassportFlipBook> createState() =>
      _DigitalPassportFlipBookState();
}

class _Leaf {
  const _Leaf({required this.front, this.back});

  final DigitalPassportPage front;
  final DigitalPassportPage? back;
}

class _DigitalPassportFlipBookState extends State<DigitalPassportFlipBook>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;
  late List<_Leaf> _leaves;

  /// How many leaves have fully opened (lie on the left). 0 = closed on cover.
  int _flipped = 0;

  /// −1 = closing a leaf (rightward), +1 = opening outward (leftward).
  int _turnDir = 1;

  /// Leaf index currently animating, or -1.
  int _turningLeaf = -1;

  double _drag = 0;

  /// Why: one hold buzz per drag arming — not every pixel of movement.
  bool _holdArmedHaptic = false;

  /// Which side of the spine the drag started on.
  /// +1 = right leaf, −1 = left leaf, 0 = unset.
  /// Why: each page owns its leaf — left opens/closes the left leaf; right the right.
  int _dragSide = 0;

  @override
  void initState() {
    super.initState();
    _leaves = _buildLeaves(widget.book.pages);
    _flipped = _flippedForPageIndex(widget.initialIndex);
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    )..addStatusListener(_onAnimStatus);
  }

  @override
  void didUpdateWidget(covariant DigitalPassportFlipBook oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.book.id != widget.book.id ||
        oldWidget.book.pages.length != widget.book.pages.length) {
      _leaves = _buildLeaves(widget.book.pages);
      _flipped = _flipped.clamp(0, _leaves.length);
      _notifyPage();
    }
  }

  @override
  void dispose() {
    _anim.removeStatusListener(_onAnimStatus);
    _anim.dispose();
    super.dispose();
  }

  static List<_Leaf> _buildLeaves(List<DigitalPassportPage> pages) {
    final leaves = <_Leaf>[];
    for (var i = 0; i < pages.length; i += 2) {
      leaves.add(
        _Leaf(
          front: pages[i],
          back: i + 1 < pages.length ? pages[i + 1] : null,
        ),
      );
    }
    return leaves;
  }

  int _flippedForPageIndex(int pageIndex) {
    if (_leaves.isEmpty) return 0;
    if (pageIndex <= 0) return 0;
    return ((pageIndex + 1) ~/ 2).clamp(0, _leaves.length);
  }

  int get _pageIndex {
    if (_flipped <= 0) return 0;
    if (_flipped >= _leaves.length) {
      final last = _leaves.last;
      return last.back?.index ?? last.front.index;
    }
    final left = _leaves[_flipped - 1].back;
    return left?.index ?? _leaves[_flipped - 1].front.index;
  }

  void _notifyPage() => widget.onPageChanged?.call(_pageIndex);

  void _onAnimStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    setState(() {
      if (_turnDir > 0) {
        _flipped = (_flipped + 1).clamp(0, _leaves.length);
      } else {
        _flipped = (_flipped - 1).clamp(0, _leaves.length);
      }
      _turningLeaf = -1;
      _drag = 0;
      _anim.value = 0;
    });
    _notifyPage();
  }

  bool get _canOpen => _flipped < _leaves.length;
  bool get _canClose => _flipped > 0;

  Future<void> _startTurn({required bool openOutward, double from = 0}) async {
    if (_anim.isAnimating || widget.book.pages.isEmpty) return;
    if (openOutward && !_canOpen) return;
    if (!openOutward && !_canClose) return;
    // Why: subtle tick on leaf open/close (portrait + landscape share this path).
    await AppHaptics.light();
    if (!mounted) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      setState(() {
        _flipped = openOutward
            ? (_flipped + 1).clamp(0, _leaves.length)
            : (_flipped - 1).clamp(0, _leaves.length);
      });
      _notifyPage();
      return;
    }
    setState(() {
      _turnDir = openOutward ? 1 : -1;
      _turningLeaf = openOutward ? _flipped : _flipped - 1;
      _drag = 0;
      _holdArmedHaptic = false;
    });
    _anim.forward(from: from.clamp(0.0, 1.0));
  }

  void _onDragStart(
    DragStartDetails d,
    double spineLocalX,
    BuildContext hitContext,
  ) {
    if (_anim.isAnimating || _leaves.isEmpty) return;
    final box = hitContext.findRenderObject() as RenderBox?;
    if (box == null) return;
    final local = box.globalToLocal(d.globalPosition);
    // Why: side selects the leaf; drag then opens or closes that same leaf.
    final side = local.dx >= spineLocalX ? 1 : -1;
    if (side > 0 && !_canOpen) {
      _dragSide = 0;
      return;
    }
    if (side < 0 && !_canClose) {
      _dragSide = 0;
      return;
    }
    _dragSide = side;
    setState(() {
      _drag = 0;
      // Right page → right stack leaf (open/close scrub). Left → left leaf.
      _turnDir = side > 0 ? 1 : -1;
      _turningLeaf = side > 0 ? _flipped : _flipped - 1;
    });
  }

  void _onDragUpdate(DragUpdateDetails d, double pageWidth) {
    if (_anim.isAnimating || _leaves.isEmpty) return;
    if (MediaQuery.disableAnimationsOf(context)) return;
    if (_dragSide == 0 || _turningLeaf < 0) return;
    final delta = d.primaryDelta ?? 0;
    // Progress 0..1 for the armed leaf. Right: leftward opens. Left: rightward closes.
    // Opposite drag reduces progress so the same leaf can reopen / unclose.
    final next = _dragSide > 0
        ? (_drag - delta / pageWidth).clamp(0.0, 1.0)
        : (_drag + delta / pageWidth).clamp(0.0, 1.0);
    final armed = next >= 0.12;
    if (armed && !_holdArmedHaptic) {
      _holdArmedHaptic = true;
      // Why: hold/drag threshold feels like gripping the leaf before the flip.
      AppHaptics.hold();
    } else if (!armed) {
      _holdArmedHaptic = false;
    }
    setState(() => _drag = next);
  }

  void _onDragEnd(DragEndDetails d) {
    _holdArmedHaptic = false;
    final leaf = _turningLeaf;
    final dir = _turnDir;
    _dragSide = 0;
    if (_anim.isAnimating || leaf < 0) {
      setState(() {
        _drag = 0;
        _turningLeaf = -1;
      });
      return;
    }
    final vx = d.primaryVelocity ?? 0;
    final openOutward = dir > 0;
    final flungComplete = openOutward ? vx < -500 : vx > 500;
    final flungCancel = openOutward ? vx > 500 : vx < -500;
    final shouldComplete =
        !flungCancel && (_drag > 0.25 || flungComplete);
    if (shouldComplete) {
      _startTurn(openOutward: openOutward, from: _drag);
    } else {
      setState(() {
        _drag = 0;
        _turningLeaf = -1;
      });
    }
  }

  double get _turnProgress {
    if (_anim.isAnimating || _anim.value > 0) return _anim.value;
    return _drag.abs().clamp(0.0, 1.0);
  }

  /// CSS-style angle: 0 (right) → −π (open outward onto the left).
  double _angleForLeaf(int leafIndex) {
    if (leafIndex == _turningLeaf) {
      final t = _turnProgress;
      if (_turnDir > 0) return -t * math.pi;
      return -math.pi + t * math.pi;
    }
    if (leafIndex < _flipped) return -math.pi;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final pages = widget.book.pages;
    if (pages.isEmpty || _leaves.isEmpty) {
      return const Center(child: Text('No pages in this passport yet.'));
    }

    final twoPage = DigitalPassportFlipBook.useTwoPageSpread(context);
    final immersive = widget.immersive;
    final label = _spreadLabel(twoPage: twoPage);

    return Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Immersive landscape: edge-to-edge book; portrait keeps gutter.
              final pad = immersive ? 2.0 : (twoPage ? 8.0 : 12.0);
              final maxW = constraints.maxWidth - pad * 2;
              final maxH = constraints.maxHeight - pad;

              late double pageW;
              late double pageH;
              late double bookW;
              late double spineX;

              if (twoPage) {
                // Landscape: fit two passport faces side-by-side (fill height).
                pageH = math.min(maxH, maxW / (2 * _kPassportAspect));
                if (immersive) {
                  pageH = maxH;
                  pageW = math.min(pageH * _kPassportAspect, maxW / 2);
                  pageH = pageW / _kPassportAspect;
                } else {
                  pageW = pageH * _kPassportAspect;
                }
                bookW = pageW * 2;
                spineX = pageW;
              } else {
                // Portrait: full-height page on the right; left gutter lets the
                // leaf swing outward instead of clipping into the cover stack.
                pageW = math.min(maxW * 0.92, maxH * _kPassportAspect);
                pageH = pageW / _kPassportAspect;
                bookW = math.min(maxW, pageW * 1.55);
                spineX = (bookW - pageW).clamp(0.0, pageW);
              }

              // Spine X in GestureDetector local space (book is centered).
              final bookLeft = (constraints.maxWidth - bookW) / 2;
              final spineLocalX = bookLeft + spineX;

              // Why: leaves use IgnorePointer so the detector owns gestures, but
              // default deferToChild only hits the right-side shadow — left page
              // touches would fall through and never close.
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragStart: (d) =>
                    _onDragStart(d, spineLocalX, context),
                onHorizontalDragUpdate: (d) => _onDragUpdate(d, pageW),
                onHorizontalDragEnd: _onDragEnd,
                onTapUp: (details) {
                  final box = context.findRenderObject() as RenderBox?;
                  if (box == null) return;
                  final local = box.globalToLocal(details.globalPosition);
                  // Right page opens its leaf; left page closes that leaf.
                  if (local.dx >= spineLocalX) {
                    _startTurn(openOutward: true);
                  } else {
                    _startTurn(openOutward: false);
                  }
                },
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.all(pad / 2),
                    child: SizedBox(
                      width: bookW,
                      height: pageH,
                      child: AnimatedBuilder(
                        animation: _anim,
                        builder: (context, _) {
                          // Why: never ClipRect the turn — clipping the left
                          // swing makes an outward leaf look like it folds in.
                          return Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Positioned(
                                left: spineX,
                                width: pageW,
                                top: pageH * 0.04,
                                bottom: -6,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(4),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black
                                            .withValues(alpha: 0.35),
                                        blurRadius: 18,
                                        spreadRadius: 2,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              if (twoPage || spineX > 1)
                                Positioned(
                                  left: spineX - 1,
                                  top: 0,
                                  bottom: 0,
                                  width: 2,
                                  child: ColoredBox(
                                    color: Colors.black
                                        .withValues(alpha: 0.2),
                                  ),
                                ),
                              for (final i in _paintOrder())
                                _CssFlipLeaf(
                                  leaf: _leaves[i],
                                  book: widget.book,
                                  pageWidth: pageW,
                                  pageHeight: pageH,
                                  spineX: spineX,
                                  angle: _angleForLeaf(i),
                                  elevation: i == _turningLeaf
                                      ? _leaves.length + 2
                                      : (i < _flipped
                                          ? i + 1
                                          : _leaves.length - i),
                                ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        if (!immersive)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelMedium,
              textAlign: TextAlign.center,
            ),
          ),
      ],
    );
  }

  List<int> _paintOrder() {
    final flipped = <int>[];
    final resting = <int>[];
    for (var i = 0; i < _leaves.length; i++) {
      if (i == _turningLeaf) continue;
      if (i < _flipped) {
        flipped.add(i);
      } else {
        resting.add(i);
      }
    }
    final order = <int>[
      ...flipped,
      ...resting.reversed,
    ];
    if (_turningLeaf >= 0) order.add(_turningLeaf);
    return order;
  }

  String _spreadLabel({required bool twoPage}) {
    if (_flipped <= 0) {
      return 'Cover · swipe left or tap right to open';
    }
    if (_flipped >= _leaves.length) {
      final back = _leaves.last.back ?? _leaves.last.front;
      return 'Back cover · ${back.title}';
    }
    if (!twoPage) {
      // Portrait single page: face currently on the stack.
      return _leaves[_flipped].front.title;
    }
    final left = _leaves[_flipped - 1].back;
    final right = _leaves[_flipped].front;
    if (left == null) return right.title;
    return '${left.title} · ${right.title}';
  }
}

class _CssFlipLeaf extends StatelessWidget {
  const _CssFlipLeaf({
    required this.leaf,
    required this.book,
    required this.pageWidth,
    required this.pageHeight,
    required this.spineX,
    required this.angle,
    required this.elevation,
  });

  final _Leaf leaf;
  final DigitalPassportBook book;
  final double pageWidth;
  final double pageHeight;
  final double spineX;
  final double angle;
  final int elevation;

  @override
  Widget build(BuildContext context) {
    final showFront = angle.abs() <= math.pi / 2 + 0.001;
    final shade = math.sin(angle.abs()).clamp(0.0, 1.0) * 0.28;

    final face = showFront
        ? _PageFace(book: book, page: leaf.front)
        : Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()..rotateY(math.pi),
            child: leaf.back == null
                ? ColoredBox(
                    color: DigitalPassportTheme.coverColor(book.nationality),
                  )
                : _PageFace(book: book, page: leaf.back!),
          );

    return Positioned(
      left: spineX,
      top: 0,
      width: pageWidth,
      height: pageHeight,
      child: IgnorePointer(
        child: Transform(
          alignment: Alignment.centerLeft,
          // Why: negative perspective = leaf lifts toward the camera (outward).
          transform: Matrix4.identity()
            ..setEntry(3, 2, -_kPerspective)
            ..rotateY(angle),
          child: Material(
            elevation: elevation.toDouble().clamp(0, 12),
            shadowColor: Colors.black54,
            borderRadius: const BorderRadius.horizontal(
              right: Radius.circular(3),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.expand,
              children: [
                face,
                IgnorePointer(
                  child: ColoredBox(
                    color: Colors.black.withValues(alpha: shade),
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

class _PageFace extends StatelessWidget {
  const _PageFace({required this.book, required this.page});

  final DigitalPassportBook book;
  final DigitalPassportPage page;

  @override
  Widget build(BuildContext context) {
    return DigitalPassportPageFace(
      nationality: book.nationality,
      page: page,
    );
  }
}
