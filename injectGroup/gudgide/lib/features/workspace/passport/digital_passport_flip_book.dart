import 'dart:math' as math;
import 'dart:ui' show DisplayFeatureType;

import 'package:flutter/material.dart';
import 'package:gudgide/features/workspace/passport/digital_passport_models.dart';
import 'package:gudgide/features/workspace/passport/digital_passport_sample.dart';

/// Passport page aspect (ID-1 style ≈ 88×125 mm).
const double _kPassportAspect = 88 / 125;

/// Flip-book style pager for a digital passport (sample or uploaded pages).
///
/// Portrait → single leaf hinged around the spine (real booklet turn).
/// Landscape / foldable → open two-page spread; turns flip the right leaf
/// around the spine so both faces of the open book stay visible.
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

  @override
  State<DigitalPassportFlipBook> createState() =>
      _DigitalPassportFlipBookState();
}

class _DigitalPassportFlipBookState extends State<DigitalPassportFlipBook> {
  late int _index;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, widget.book.pages.length - 1);
  }

  void _setIndex(int i) {
    final clamped = i.clamp(0, widget.book.pages.length - 1);
    if (clamped == _index) return;
    setState(() => _index = clamped);
    widget.onPageChanged?.call(clamped);
  }

  /// Open-book when landscape or a fold/hinge splits left/right.
  static bool useOpenBookSpread(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final orientation = MediaQuery.orientationOf(context);
    if (orientation == Orientation.landscape || size.width > size.height) {
      return true;
    }
    final features = MediaQuery.displayFeaturesOf(context);
    for (final feature in features) {
      final isFoldOrHinge = feature.type == DisplayFeatureType.hinge ||
          feature.type == DisplayFeatureType.fold;
      if (!isFoldOrHinge) continue;
      final bounds = feature.bounds;
      if (bounds.height >= bounds.width * 2 && bounds.width > 0) {
        return true;
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final pages = widget.book.pages;
    if (pages.isEmpty) {
      return const Center(child: Text('No pages in this passport yet.'));
    }

    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final openBook = useOpenBookSpread(context);

    if (openBook) {
      return _OpenBookFlipper(
        book: widget.book,
        pageIndex: _index,
        reduceMotion: reduceMotion,
        onPageIndexChanged: _setIndex,
      );
    }

    return _PortraitLeafFlipper(
      book: widget.book,
      pageIndex: _index,
      reduceMotion: reduceMotion,
      onPageIndexChanged: _setIndex,
    );
  }
}

// --- Shared page face -------------------------------------------------------

class _PageFace extends StatelessWidget {
  const _PageFace({
    required this.book,
    required this.page,
  });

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

/// Soft booklet shadow so a leaf reads as paper, not a flat card on a desk.
class _LeafShell extends StatelessWidget {
  const _LeafShell({
    required this.width,
    required this.height,
    required this.child,
  });

  final double width;
  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 10,
            offset: const Offset(2, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

// --- Portrait: one leaf, hinged on the spine --------------------------------

class _PortraitLeafFlipper extends StatefulWidget {
  const _PortraitLeafFlipper({
    required this.book,
    required this.pageIndex,
    required this.reduceMotion,
    required this.onPageIndexChanged,
  });

  final DigitalPassportBook book;
  final int pageIndex;
  final bool reduceMotion;
  final ValueChanged<int> onPageIndexChanged;

  @override
  State<_PortraitLeafFlipper> createState() => _PortraitLeafFlipperState();
}

class _PortraitLeafFlipperState extends State<_PortraitLeafFlipper>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flip;
  double _drag = 0; // -1..1 while dragging; sign = direction
  bool _forward = true;

  @override
  void initState() {
    super.initState();
    _flip = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    )..addStatusListener((status) {
        if (status != AnimationStatus.completed) return;
        final next = _forward
            ? widget.pageIndex + 1
            : widget.pageIndex - 1;
        widget.onPageIndexChanged(next);
        _flip.value = 0;
        _drag = 0;
        setState(() {});
      });
  }

  @override
  void didUpdateWidget(covariant _PortraitLeafFlipper oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pageIndex != widget.pageIndex && !_flip.isAnimating) {
      _drag = 0;
      _flip.value = 0;
    }
  }

  @override
  void dispose() {
    _flip.dispose();
    super.dispose();
  }

  int get _pageCount => widget.book.pages.length;

  double get _progress {
    if (_flip.isAnimating || _flip.value > 0) return _flip.value;
    return _drag.abs().clamp(0.0, 1.0);
  }

  void _onDragUpdate(DragUpdateDetails d, double leafWidth) {
    if (_flip.isAnimating || widget.reduceMotion) return;
    final delta = d.primaryDelta ?? 0;
    // Drag left (negative) → turn forward; drag right → turn back.
    var next = _drag - delta / leafWidth;
    if (next > 0 && widget.pageIndex <= 0) next = 0;
    if (next < 0 && widget.pageIndex >= _pageCount - 1) next = 0;
    setState(() {
      _drag = next.clamp(-1.0, 1.0);
      _forward = _drag >= 0;
    });
  }

  void _onDragEnd(DragEndDetails d) {
    if (_flip.isAnimating || widget.reduceMotion) return;
    final vx = d.primaryVelocity ?? 0;
    final shouldComplete = _drag.abs() > 0.28 ||
        (_forward && vx < -600) ||
        (!_forward && vx > 600);
    final canTurn = _forward
        ? widget.pageIndex < _pageCount - 1
        : widget.pageIndex > 0;
    if (shouldComplete && canTurn) {
      _flip.forward(from: _drag.abs());
    } else {
      setState(() => _drag = 0);
    }
  }

  void _tapEdge({required bool forward}) {
    if (_flip.isAnimating) return;
    if (forward && widget.pageIndex >= _pageCount - 1) return;
    if (!forward && widget.pageIndex <= 0) return;
    if (widget.reduceMotion) {
      widget.onPageIndexChanged(
        forward ? widget.pageIndex + 1 : widget.pageIndex - 1,
      );
      return;
    }
    setState(() {
      _forward = forward;
      _drag = 0;
    });
    _flip.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final pages = widget.book.pages;
    final current = pages[widget.pageIndex];
    final underIndex = _forward
        ? (widget.pageIndex + 1).clamp(0, _pageCount - 1)
        : (widget.pageIndex - 1).clamp(0, _pageCount - 1);
    final under = pages[underIndex];

    return Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final maxW = constraints.maxWidth - 32;
              final maxH = constraints.maxHeight - 8;
              final widthFromHeight = maxH * _kPassportAspect;
              final leafW = math.min(maxW, widthFromHeight);
              final leafH = leafW / _kPassportAspect;

              return GestureDetector(
                onHorizontalDragUpdate: (d) => _onDragUpdate(d, leafW),
                onHorizontalDragEnd: _onDragEnd,
                child: AnimatedBuilder(
                  animation: _flip,
                  builder: (context, _) {
                    final t = _progress;
                    final angle = t * math.pi;

                    return Stack(
                      alignment: Alignment.center,
                      children: [
                        // Under leaf (next or previous) — stays flat on the “desk”
                        // only as the sheet beneath the turning leaf.
                        _LeafShell(
                          width: leafW,
                          height: leafH,
                          child: _PageFace(book: widget.book, page: under),
                        ),
                        // Turning leaf hinged on the spine.
                        if (t < 1.0 - 1e-3)
                          _HingedLeaf(
                            width: leafW,
                            height: leafH,
                            angle: _forward ? -angle : angle,
                            hinge: _forward
                                ? Alignment.centerLeft
                                : Alignment.centerRight,
                            // Past 90°: show the reverse face (destination page).
                            child: angle <= math.pi / 2
                                ? _PageFace(book: widget.book, page: current)
                                : Transform(
                                    alignment: Alignment.center,
                                    transform: Matrix4.identity()
                                      ..rotateY(math.pi),
                                    child: _PageFace(
                                      book: widget.book,
                                      page: under,
                                    ),
                                  ),
                          ),
                        // Invisible edge tap targets for accessibility.
                        Positioned(
                          left: 0,
                          top: 0,
                          bottom: 0,
                          width: constraints.maxWidth * 0.22,
                          child: GestureDetector(
                            behavior: HitTestBehavior.translucent,
                            onTap: () => _tapEdge(forward: false),
                          ),
                        ),
                        Positioned(
                          right: 0,
                          top: 0,
                          bottom: 0,
                          width: constraints.maxWidth * 0.22,
                          child: GestureDetector(
                            behavior: HitTestBehavior.translucent,
                            onTap: () => _tapEdge(forward: true),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            '${widget.pageIndex + 1} / ${pages.length} · ${current.title}',
            style: Theme.of(context).textTheme.labelMedium,
          ),
        ),
      ],
    );
  }
}

class _HingedLeaf extends StatelessWidget {
  const _HingedLeaf({
    required this.width,
    required this.height,
    required this.angle,
    required this.hinge,
    required this.child,
  });

  final double width;
  final double height;
  final double angle;
  final Alignment hinge;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Darken as the leaf turns toward edge-on (paper thickness cue).
    final shade = (math.sin(angle.abs()).clamp(0.0, 1.0)) * 0.35;
    return Transform(
      alignment: hinge,
      transform: Matrix4.identity()
        ..setEntry(3, 2, 0.0015)
        ..rotateY(angle),
      child: _LeafShell(
        width: width,
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            child,
            IgnorePointer(
              child: ColoredBox(
                color: Colors.black.withValues(alpha: shade),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// --- Landscape / foldable: open book, both pages visible --------------------

class _OpenBookFlipper extends StatefulWidget {
  const _OpenBookFlipper({
    required this.book,
    required this.pageIndex,
    required this.reduceMotion,
    required this.onPageIndexChanged,
  });

  final DigitalPassportBook book;
  final int pageIndex;
  final bool reduceMotion;
  final ValueChanged<int> onPageIndexChanged;

  @override
  State<_OpenBookFlipper> createState() => _OpenBookFlipperState();
}

class _OpenBookFlipperState extends State<_OpenBookFlipper>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flip;
  double _drag = 0;
  bool _forward = true;

  @override
  void initState() {
    super.initState();
    _flip = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
    )..addStatusListener((status) {
        if (status != AnimationStatus.completed) return;
        final left = _spreadLeft(widget.pageIndex);
        final nextLeft = _forward ? left + 2 : left - 2;
        widget.onPageIndexChanged(nextLeft.clamp(0, widget.book.pages.length - 1));
        _flip.value = 0;
        _drag = 0;
        setState(() {});
      });
  }

  @override
  void didUpdateWidget(covariant _OpenBookFlipper oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pageIndex != widget.pageIndex && !_flip.isAnimating) {
      _drag = 0;
      _flip.value = 0;
    }
  }

  @override
  void dispose() {
    _flip.dispose();
    super.dispose();
  }

  static int _spreadLeft(int index) => (index ~/ 2) * 2;

  int get _pageCount => widget.book.pages.length;

  double get _progress {
    if (_flip.isAnimating || _flip.value > 0) return _flip.value;
    return _drag.abs().clamp(0.0, 1.0);
  }

  Rect? _verticalSpine(BuildContext context) {
    final features = MediaQuery.displayFeaturesOf(context);
    for (final feature in features) {
      final isFoldOrHinge = feature.type == DisplayFeatureType.hinge ||
          feature.type == DisplayFeatureType.fold;
      if (!isFoldOrHinge) continue;
      final bounds = feature.bounds;
      if (bounds.height >= bounds.width * 2 && bounds.width > 0) {
        return bounds;
      }
    }
    return null;
  }

  void _onDragUpdate(DragUpdateDetails d, double leafWidth) {
    if (_flip.isAnimating || widget.reduceMotion) return;
    final delta = d.primaryDelta ?? 0;
    var next = _drag - delta / leafWidth;
    final left = _spreadLeft(widget.pageIndex);
    if (next > 0 && left + 2 >= _pageCount) next = 0;
    if (next < 0 && left <= 0) next = 0;
    setState(() {
      _drag = next.clamp(-1.0, 1.0);
      _forward = _drag >= 0;
    });
  }

  void _onDragEnd(DragEndDetails d) {
    if (_flip.isAnimating || widget.reduceMotion) return;
    final vx = d.primaryVelocity ?? 0;
    final left = _spreadLeft(widget.pageIndex);
    final canTurn = _forward ? left + 2 < _pageCount : left > 0;
    final shouldComplete = _drag.abs() > 0.28 ||
        (_forward && vx < -600) ||
        (!_forward && vx > 600);
    if (shouldComplete && canTurn) {
      _flip.forward(from: _drag.abs());
    } else {
      setState(() => _drag = 0);
    }
  }

  void _step({required bool forward}) {
    if (_flip.isAnimating) return;
    final left = _spreadLeft(widget.pageIndex);
    if (forward && left + 2 >= _pageCount) return;
    if (!forward && left <= 0) return;
    if (widget.reduceMotion) {
      widget.onPageIndexChanged(
        (forward ? left + 2 : left - 2).clamp(0, _pageCount - 1),
      );
      return;
    }
    setState(() {
      _forward = forward;
      _drag = 0;
    });
    _flip.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final pages = widget.book.pages;
    final leftIndex = _spreadLeft(widget.pageIndex);
    final rightIndex = leftIndex + 1;
    final left = pages[leftIndex.clamp(0, _pageCount - 1)];
    final right =
        rightIndex < _pageCount ? pages[rightIndex] : null;

    final nextLeftIndex = _forward ? leftIndex + 2 : leftIndex - 2;
    final nextRightIndex = nextLeftIndex + 1;
    final hasNextSpread =
        nextLeftIndex >= 0 && nextLeftIndex < _pageCount;
    final nextLeft =
        hasNextSpread ? pages[nextLeftIndex.clamp(0, _pageCount - 1)] : null;
    final nextRight = hasNextSpread && nextRightIndex < _pageCount
        ? pages[nextRightIndex]
        : null;

    final spine = _verticalSpine(context);

    return Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              const navWidth = 40.0;
              final hingeReserve = spine?.width ?? 0;
              final usableWidth = (constraints.maxWidth -
                      navWidth * 2 -
                      hingeReserve)
                  .clamp(0.0, double.infinity);
              final usableHeight = constraints.maxHeight;
              final maxPageWidth = usableWidth / 2;
              final widthFromHeight = usableHeight * _kPassportAspect;
              final pageW = math.min(maxPageWidth, widthFromHeight);
              final pageH = pageW / _kPassportAspect;
              final spineGap =
                  math.max(4.0, hingeReserve > 0 ? hingeReserve : 6.0);

              return Row(
                children: [
                  SizedBox(
                    width: navWidth,
                    child: IconButton(
                      tooltip: 'Previous spread',
                      onPressed: leftIndex <= 0
                          ? null
                          : () => _step(forward: false),
                      icon: const Icon(Icons.chevron_left),
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      onHorizontalDragUpdate: (d) =>
                          _onDragUpdate(d, pageW),
                      onHorizontalDragEnd: _onDragEnd,
                      child: AnimatedBuilder(
                        animation: _flip,
                        builder: (context, _) {
                          final t = _progress;
                          final angle = t * math.pi;

                          Widget face(DigitalPassportPage? page) {
                            if (page == null) {
                              return SizedBox(width: pageW, height: pageH);
                            }
                            return _LeafShell(
                              width: pageW,
                              height: pageH,
                              child: _PageFace(
                                book: widget.book,
                                page: page,
                              ),
                            );
                          }

                          // While a leaf turns, keep the far page of the
                          // destination spread under the hinge so the open
                          // book always shows two faces (not a desk slide).
                          final DigitalPassportPage baseLeftPage;
                          final DigitalPassportPage? baseRightPage;
                          if (t > 0 && _forward && hasNextSpread) {
                            // After 90° the leaf’s back is the next left face;
                            // swap the under-left so the open book stays coherent.
                            baseLeftPage =
                                t > 0.5 ? (nextLeft ?? left) : left;
                            baseRightPage = nextRight;
                          } else if (t > 0 && !_forward && hasNextSpread) {
                            baseLeftPage = nextLeft ?? left;
                            baseRightPage =
                                t > 0.5 ? (nextRight ?? right) : right;
                          } else {
                            baseLeftPage = left;
                            baseRightPage = right;
                          }

                          return Center(
                            child: SizedBox(
                              width: pageW * 2 + spineGap,
                              height: pageH,
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  // Full open book underneath (both sides).
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      face(baseLeftPage),
                                      SizedBox(width: spineGap),
                                      face(baseRightPage),
                                    ],
                                  ),
                                  // Spine cue (foldable hinge or printed gutter).
                                  Positioned(
                                    left: pageW,
                                    width: spineGap,
                                    top: 0,
                                    bottom: 0,
                                    child: Center(
                                      child: Container(
                                        width: 2,
                                        height: pageH * 0.94,
                                        color: Colors.black26,
                                      ),
                                    ),
                                  ),
                                  // Turning leaf: forward flips the right page
                                  // around the spine; back flips the left page.
                                  if (t > 0 && t < 1.0 - 1e-3) ...[
                                    if (_forward && right != null)
                                      Positioned(
                                        left: pageW + spineGap,
                                        child: _HingedLeaf(
                                          width: pageW,
                                          height: pageH,
                                          angle: -angle,
                                          hinge: Alignment.centerLeft,
                                          child: angle <= math.pi / 2
                                              ? _PageFace(
                                                  book: widget.book,
                                                  page: right,
                                                )
                                              : Transform(
                                                  alignment: Alignment.center,
                                                  transform: Matrix4.identity()
                                                    ..rotateY(math.pi),
                                                  child: nextLeft == null
                                                      ? const SizedBox.shrink()
                                                      : _PageFace(
                                                          book: widget.book,
                                                          page: nextLeft,
                                                        ),
                                                ),
                                        ),
                                      ),
                                    if (!_forward)
                                      Positioned(
                                        left: 0,
                                        child: _HingedLeaf(
                                          width: pageW,
                                          height: pageH,
                                          angle: angle,
                                          hinge: Alignment.centerRight,
                                          child: angle <= math.pi / 2
                                              ? _PageFace(
                                                  book: widget.book,
                                                  page: left,
                                                )
                                              : Transform(
                                                  alignment: Alignment.center,
                                                  transform: Matrix4.identity()
                                                    ..rotateY(math.pi),
                                                  child: nextRight == null
                                                      ? const SizedBox.shrink()
                                                      : _PageFace(
                                                          book: widget.book,
                                                          page: nextRight,
                                                        ),
                                                ),
                                        ),
                                      ),
                                  ],
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  SizedBox(
                    width: navWidth,
                    child: IconButton(
                      tooltip: 'Next spread',
                      onPressed: rightIndex >= _pageCount - 1
                          ? null
                          : () => _step(forward: true),
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            right == null
                ? '${leftIndex + 1} / ${pages.length}'
                : '${leftIndex + 1}–${rightIndex + 1} / ${pages.length}',
            style: Theme.of(context).textTheme.labelMedium,
          ),
        ),
      ],
    );
  }
}
