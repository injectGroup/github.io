import 'dart:math' as math;
import 'dart:ui' show DisplayFeatureType;

import 'package:flutter/material.dart';
import 'package:gudgide/features/workspace/passport/digital_passport_models.dart';
import 'package:gudgide/features/workspace/passport/digital_passport_sample.dart';

/// Passport page aspect (ID-1 style ≈ 88×125 mm).
const double _kPassportAspect = 88 / 125;

/// Perspective factor matching CSS `perspective` on flip-book demos.
const double _kPerspective = 0.0012;

/// CSS-book-style 3D passport flipper.
///
/// Leaves open **outward** around the spine (`rotateY` 0 → −π).
/// - **Portrait (vertical):** open two-page spread.
/// - **Landscape (horizontal):** single page (chrome can hide for space).
/// Foldables with a vertical hinge keep the two-page passport spread.
class DigitalPassportFlipBook extends StatefulWidget {
  const DigitalPassportFlipBook({
    super.key,
    required this.book,
    this.initialIndex = 0,
    this.onPageChanged,
  });

  final DigitalPassportBook book;
  final int initialIndex;
  final ValueChanged<int>? onPageChanged;

  /// Portrait / book-style foldable → two pages. Landscape → one page.
  static bool useTwoPageSpread(BuildContext context) {
    for (final feature in MediaQuery.displayFeaturesOf(context)) {
      final isFoldOrHinge = feature.type == DisplayFeatureType.hinge ||
          feature.type == DisplayFeatureType.fold;
      if (!isFoldOrHinge) continue;
      final b = feature.bounds;
      // Tall hinge = passport opened on a foldable.
      if (b.height >= b.width * 2 && b.width > 0) return true;
    }
    final size = MediaQuery.sizeOf(context);
    final orientation = MediaQuery.orientationOf(context);
    // Vertical phone → two pages; horizontal phone → one page.
    if (orientation == Orientation.portrait && size.height >= size.width) {
      return true;
    }
    return false;
  }

  /// Hide Pages|Flip menu in landscape so the single page can use the width.
  static bool hideFlipChrome(BuildContext context) {
    return MediaQuery.orientationOf(context) == Orientation.landscape ||
        MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;
  }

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

  void _startTurn({required bool openOutward, double from = 0}) {
    if (_anim.isAnimating || widget.book.pages.isEmpty) return;
    if (openOutward && !_canOpen) return;
    if (!openOutward && !_canClose) return;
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
    });
    _anim.forward(from: from.clamp(0.0, 1.0));
  }

  void _onDragUpdate(DragUpdateDetails d, double pageWidth) {
    if (_anim.isAnimating || _leaves.isEmpty) return;
    if (MediaQuery.disableAnimationsOf(context)) return;
    final delta = d.primaryDelta ?? 0;
    var next = _drag - delta / pageWidth;
    if (next > 0 && !_canOpen) next = 0;
    if (next < 0 && !_canClose) next = 0;
    setState(() {
      _drag = next.clamp(-1.0, 1.0);
      if (_drag > 0) {
        _turnDir = 1;
        _turningLeaf = _flipped;
      } else if (_drag < 0) {
        _turnDir = -1;
        _turningLeaf = _flipped - 1;
      } else {
        _turningLeaf = -1;
      }
    });
  }

  void _onDragEnd(DragEndDetails d) {
    if (_anim.isAnimating || _turningLeaf < 0) {
      setState(() {
        _drag = 0;
        _turningLeaf = -1;
      });
      return;
    }
    final vx = d.primaryVelocity ?? 0;
    final openOutward = _turnDir > 0;
    final shouldComplete = _drag.abs() > 0.25 ||
        (openOutward && vx < -500) ||
        (!openOutward && vx > 500);
    if (shouldComplete) {
      _startTurn(openOutward: openOutward, from: _drag.abs());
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
    final label = _spreadLabel(twoPage: twoPage);

    return Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final pad = twoPage ? 12.0 : 8.0;
              final maxW = constraints.maxWidth - pad * 2;
              final maxH = constraints.maxHeight - pad;

              late final double pageW;
              late final double pageH;
              late final double bookW;
              late final double spineX;

              if (twoPage) {
                pageH = math.min(maxH, maxW / (2 * _kPassportAspect));
                pageW = pageH * _kPassportAspect;
                bookW = pageW * 2;
                spineX = pageW;
              } else {
                // Horizontal: one page fills the short axis.
                pageH = math.min(maxH, maxW / _kPassportAspect);
                pageW = pageH * _kPassportAspect;
                bookW = pageW;
                spineX = 0;
              }

              return GestureDetector(
                onHorizontalDragUpdate: (d) => _onDragUpdate(d, pageW),
                onHorizontalDragEnd: _onDragEnd,
                onTapUp: (details) {
                  final box = context.findRenderObject() as RenderBox?;
                  if (box == null) return;
                  final local = box.globalToLocal(details.globalPosition);
                  final mid = box.size.width / 2;
                  if (local.dx >= mid) {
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
                          final stack = Stack(
                            clipBehavior:
                                twoPage ? Clip.none : Clip.hardEdge,
                            children: [
                              Positioned(
                                left: 0,
                                right: 0,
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
                              if (twoPage)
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
                          // One-page landscape: clip leaves that swing left
                          // out of the single-page frame.
                          return twoPage ? stack : ClipRect(child: stack);
                        },
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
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
      return twoPage
          ? 'Cover · swipe left or tap right to open'
          : 'Cover · swipe to turn';
    }
    if (_flipped >= _leaves.length) {
      final back = _leaves.last.back ?? _leaves.last.front;
      return 'Back cover · ${back.title}';
    }
    if (!twoPage) {
      // Single-page: show the face currently on the right stack.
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
          transform: Matrix4.identity()
            ..setEntry(3, 2, _kPerspective)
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
