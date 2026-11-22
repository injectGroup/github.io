import 'dart:math' as math;
import 'dart:ui' show DisplayFeatureType;

import 'package:flutter/material.dart';
import 'package:gudgide/features/workspace/passport/digital_passport_models.dart';
import 'package:gudgide/features/workspace/passport/digital_passport_sample.dart';

/// Internal flip axis derived from device orientation / foldables — not user-toggled.
enum DigitalPassportFlipAxis { horizontal, vertical }

/// Passport page aspect (ID-1 style ≈ 88×125 mm).
const double _kPassportAspect = 88 / 125;

/// Flip-book style pager for a digital passport (sample or uploaded pages).
///
/// Portrait → vertical stack flip. Landscape / book-style foldable → open
/// two-page spread that fills the usable area like a physical passport.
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
  late final PageController _controller;
  late int _index;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, widget.book.pages.length - 1);
    _controller = PageController(initialPage: _index);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _setIndex(int i) {
    setState(() => _index = i);
    widget.onPageChanged?.call(i);
  }

  /// Open-book when the device is held landscape or a fold/hinge splits left/right.
  static bool _useOpenBookSpread(BuildContext context) {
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
      // Tall thin feature = vertical spine (book opened flat).
      final bounds = feature.bounds;
      if (bounds.height >= bounds.width * 2 && bounds.width > 0) {
        return true;
      }
    }
    return false;
  }

  static DigitalPassportFlipAxis _axisFor(BuildContext context) {
    return _useOpenBookSpread(context)
        ? DigitalPassportFlipAxis.horizontal
        : DigitalPassportFlipAxis.vertical;
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final pages = widget.book.pages;
    if (pages.isEmpty) {
      return const Center(child: Text('No pages in this passport yet.'));
    }

    final showSpread = _useOpenBookSpread(context);
    final axis = _axisFor(context);

    if (showSpread) {
      return _OpenBookSpread(
        book: widget.book,
        index: _index,
        onChanged: (i) {
          _setIndex(i);
          if (_controller.hasClients) {
            _controller.jumpToPage(i.clamp(0, pages.length - 1));
          }
        },
      );
    }

    // Keep PageView in sync after leaving landscape/foldable spread.
    if (_controller.hasClients) {
      final current = _controller.page?.round();
      if (current != null && current != _index) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !_controller.hasClients) return;
          _controller.jumpToPage(_index.clamp(0, pages.length - 1));
        });
      }
    }

    return Column(
      children: [
        Expanded(
          child: PageView.builder(
            key: ValueKey(axis),
            controller: _controller,
            scrollDirection: axis == DigitalPassportFlipAxis.horizontal
                ? Axis.horizontal
                : Axis.vertical,
            itemCount: pages.length,
            onPageChanged: _setIndex,
            itemBuilder: (context, i) {
              final page = pages[i];
              final child = AspectRatio(
                aspectRatio: _kPassportAspect,
                child: DigitalPassportPageFace(
                  nationality: widget.book.nationality,
                  page: page,
                ),
              );
              if (reduceMotion) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: child,
                  ),
                );
              }
              return AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  double pageOffset = 0;
                  if (_controller.hasClients &&
                      _controller.position.haveDimensions) {
                    pageOffset = (_controller.page ?? _index.toDouble()) - i;
                  } else {
                    pageOffset = (_index - i).toDouble();
                  }
                  final clamped = pageOffset.clamp(-1.0, 1.0);
                  final angle = clamped *
                      (axis == DigitalPassportFlipAxis.horizontal
                          ? (math.pi / 2.4)
                          : (math.pi / 3.2));
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Transform(
                        alignment: axis == DigitalPassportFlipAxis.horizontal
                            ? (clamped < 0
                                ? Alignment.centerLeft
                                : Alignment.centerRight)
                            : (clamped < 0
                                ? Alignment.topCenter
                                : Alignment.bottomCenter),
                        transform: Matrix4.identity()
                          ..setEntry(3, 2, 0.0012)
                          ..rotateY(
                            axis == DigitalPassportFlipAxis.horizontal
                                ? -angle
                                : 0,
                          )
                          ..rotateX(
                            axis == DigitalPassportFlipAxis.vertical
                                ? angle
                                : 0,
                          ),
                        child: child,
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            '${_index + 1} / ${pages.length} · ${pages[_index].title}',
            style: Theme.of(context).textTheme.labelMedium,
          ),
        ),
      ],
    );
  }
}

/// Landscape / foldable open-book: left + right pages sized like a passport.
class _OpenBookSpread extends StatelessWidget {
  const _OpenBookSpread({
    required this.book,
    required this.index,
    required this.onChanged,
  });

  final DigitalPassportBook book;
  final int index;
  final ValueChanged<int> onChanged;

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

  @override
  Widget build(BuildContext context) {
    final pages = book.pages;
    final leftIndex = (index ~/ 2) * 2;
    final rightIndex = leftIndex + 1;
    final left = pages[leftIndex.clamp(0, pages.length - 1)];
    final right = rightIndex < pages.length ? pages[rightIndex] : null;
    final spine = _verticalSpine(context);

    return Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              const navWidth = 40.0;
              // Reserve hinge width so page faces sit in each pane like a real passport.
              final hingeReserve = spine?.width ?? 0;
              final usableWidth = (constraints.maxWidth -
                      navWidth * 2 -
                      hingeReserve)
                  .clamp(0.0, double.infinity);
              final usableHeight = constraints.maxHeight;
              // Two pages side-by-side at passport aspect; fit to the smaller limit.
              final maxPageWidth = usableWidth / 2;
              final widthFromHeight = usableHeight * _kPassportAspect;
              final pageWidth = math.min(maxPageWidth, widthFromHeight);
              final pageHeight = pageWidth / _kPassportAspect;
              final spineGap =
                  math.max(4.0, hingeReserve > 0 ? hingeReserve : 4.0);

              Widget pageFace(DigitalPassportPage? page) {
                if (page == null) {
                  return SizedBox(width: pageWidth, height: pageHeight);
                }
                return SizedBox(
                  width: pageWidth,
                  height: pageHeight,
                  child: DigitalPassportPageFace(
                    nationality: book.nationality,
                    page: page,
                  ),
                );
              }

              return Row(
                children: [
                  SizedBox(
                    width: navWidth,
                    child: IconButton(
                      tooltip: 'Previous spread',
                      onPressed: leftIndex <= 0
                          ? null
                          : () => onChanged(leftIndex - 2),
                      icon: const Icon(Icons.chevron_left),
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          pageFace(left),
                          SizedBox(
                            width: spineGap,
                            height: pageHeight,
                            child: Center(
                              child: Container(
                                width: 2,
                                height: pageHeight * 0.92,
                                color: Colors.black26,
                              ),
                            ),
                          ),
                          pageFace(right),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(
                    width: navWidth,
                    child: IconButton(
                      tooltip: 'Next spread',
                      onPressed: rightIndex >= pages.length - 1
                          ? null
                          : () => onChanged(leftIndex + 2),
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
