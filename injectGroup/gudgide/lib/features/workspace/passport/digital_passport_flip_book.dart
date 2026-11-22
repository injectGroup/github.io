import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:gudgide/features/workspace/passport/digital_passport_models.dart';
import 'package:gudgide/features/workspace/passport/digital_passport_sample.dart';

enum DigitalPassportFlipAxis { horizontal, vertical }

/// Flip-book style pager for a digital passport (sample or uploaded pages).
class DigitalPassportFlipBook extends StatefulWidget {
  const DigitalPassportFlipBook({
    super.key,
    required this.book,
    required this.axis,
    this.initialIndex = 0,
    this.onPageChanged,
  });

  final DigitalPassportBook book;
  final DigitalPassportFlipAxis axis;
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
  void didUpdateWidget(covariant DigitalPassportFlipBook oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.axis != widget.axis) {
      // Keep page; rebuild with new scroll direction via new PageView.
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final pages = widget.book.pages;
    if (pages.isEmpty) {
      return const Center(child: Text('No pages in this passport yet.'));
    }

    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final showSpread =
        isLandscape && widget.axis == DigitalPassportFlipAxis.horizontal;

    if (showSpread) {
      return _OpenBookSpread(
        book: widget.book,
        index: _index,
        onChanged: (i) {
          setState(() => _index = i);
          widget.onPageChanged?.call(i);
        },
      );
    }

    return Column(
      children: [
        Expanded(
          child: PageView.builder(
            key: ValueKey(widget.axis),
            controller: _controller,
            scrollDirection: widget.axis == DigitalPassportFlipAxis.horizontal
                ? Axis.horizontal
                : Axis.vertical,
            itemCount: pages.length,
            onPageChanged: (i) {
              setState(() => _index = i);
              widget.onPageChanged?.call(i);
            },
            itemBuilder: (context, i) {
              final page = pages[i];
              final child = AspectRatio(
                aspectRatio: 88 / 125,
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
                      (widget.axis == DigitalPassportFlipAxis.horizontal
                          ? (math.pi / 2.4)
                          : (math.pi / 3.2));
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Transform(
                        alignment: widget.axis ==
                                DigitalPassportFlipAxis.horizontal
                            ? (clamped < 0
                                ? Alignment.centerLeft
                                : Alignment.centerRight)
                            : (clamped < 0
                                ? Alignment.topCenter
                                : Alignment.bottomCenter),
                        transform: Matrix4.identity()
                          ..setEntry(3, 2, 0.0012)
                          ..rotateY(
                            widget.axis == DigitalPassportFlipAxis.horizontal
                                ? -angle
                                : 0,
                          )
                          ..rotateX(
                            widget.axis == DigitalPassportFlipAxis.vertical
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

/// Landscape open-book: left + right pages as a pair.
class _OpenBookSpread extends StatelessWidget {
  const _OpenBookSpread({
    required this.book,
    required this.index,
    required this.onChanged,
  });

  final DigitalPassportBook book;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final pages = book.pages;
    final leftIndex = (index ~/ 2) * 2;
    final rightIndex = leftIndex + 1;
    final left = pages[leftIndex.clamp(0, pages.length - 1)];
    final right = rightIndex < pages.length ? pages[rightIndex] : null;

    return Column(
      children: [
        Expanded(
          child: Row(
            children: [
              IconButton(
                tooltip: 'Previous spread',
                onPressed: leftIndex <= 0
                    ? null
                    : () => onChanged(leftIndex - 2),
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Row(
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: AspectRatio(
                          aspectRatio: 88 / 125,
                          child: DigitalPassportPageFace(
                            nationality: book.nationality,
                            page: left,
                          ),
                        ),
                      ),
                    ),
                    Container(width: 2, color: Colors.black26),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: right == null
                            ? const SizedBox.shrink()
                            : AspectRatio(
                                aspectRatio: 88 / 125,
                                child: DigitalPassportPageFace(
                                  nationality: book.nationality,
                                  page: right,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Next spread',
                onPressed: rightIndex >= pages.length - 1
                    ? null
                    : () => onChanged(leftIndex + 2),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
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
