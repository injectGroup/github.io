import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:gudgide/core/app_haptics.dart';
import 'package:gudgide/features/workspace/id_cards/digital_id_card_models.dart';
import 'package:gudgide/features/workspace/id_cards/digital_id_card_sample.dart';
import 'package:gudgide/features/workspace/id_cards/digital_national_id_models.dart';

/// 2-face (or single-face) digital ID card flip.
///
/// Why: licences / NIN cards are plastic faces — not passport leaf books.
class DigitalIdCardFlip extends StatefulWidget {
  const DigitalIdCardFlip({
    super.key,
    required this.country,
    required this.pages,
    required this.headline,
    this.nationalKind,
    this.initialIndex = 0,
    this.onPageChanged,
  });

  final DigitalIdCountry country;
  final List<DigitalIdPage> pages;
  final String headline;
  final DigitalNationalIdKind? nationalKind;
  final int initialIndex;
  final ValueChanged<int>? onPageChanged;

  @override
  State<DigitalIdCardFlip> createState() => _DigitalIdCardFlipState();
}

class _DigitalIdCardFlipState extends State<DigitalIdCardFlip>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late int _index;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, math.max(0, widget.pages.length - 1));
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
      value: _index == 0 ? 0 : 1,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _flipTo(int next) async {
    if (widget.pages.length < 2) return;
    final target = next.clamp(0, widget.pages.length - 1);
    if (target == _index) return;
    final reduce = MediaQuery.disableAnimationsOf(context);
    await AppHaptics.selection();
    if (reduce) {
      _controller.value = target == 0 ? 0 : 1;
    } else if (target > _index) {
      await _controller.forward();
    } else {
      await _controller.reverse();
    }
    if (!mounted) return;
    setState(() => _index = target);
    widget.onPageChanged?.call(_index);
  }

  void _toggle() {
    if (widget.pages.length < 2) return;
    _flipTo(_index == 0 ? 1 : 0);
  }

  @override
  Widget build(BuildContext context) {
    final landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final pages = widget.pages;
    if (pages.isEmpty) {
      return const Center(child: Text('No pages'));
    }

    // Landscape with 2 faces: show both side-by-side (no flip needed).
    if (landscape && pages.length >= 2) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            for (var i = 0; i < 2; i++) ...[
              if (i > 0) const SizedBox(width: 12),
              Expanded(
                child: AspectRatio(
                  aspectRatio: 1.586,
                  child: DigitalIdCardPageFace(
                    country: widget.country,
                    page: pages[i],
                    headline: widget.headline,
                    nationalKind: widget.nationalKind,
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    }

    final single = pages.length == 1;
    return GestureDetector(
      onTap: single ? null : _toggle,
      onHorizontalDragEnd: single
          ? null
          : (details) {
              final v = details.primaryVelocity ?? 0;
              if (v < -120) {
                _flipTo(1);
              } else if (v > 120) {
                _flipTo(0);
              }
            },
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: AspectRatio(
            aspectRatio: 1.586,
            child: single
                ? DigitalIdCardPageFace(
                    country: widget.country,
                    page: pages.first,
                    headline: widget.headline,
                    nationalKind: widget.nationalKind,
                  )
                : AnimatedBuilder(
                    animation: _controller,
                    builder: (context, _) {
                      final t = _controller.value;
                      final showBack = t >= 0.5;
                      final angle = t * math.pi;
                      return Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.identity()
                          ..setEntry(3, 2, 0.0012)
                          ..rotateY(angle),
                        child: Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.identity()
                            ..rotateY(showBack ? math.pi : 0),
                          child: DigitalIdCardPageFace(
                            country: widget.country,
                            page: showBack ? pages[1] : pages[0],
                            headline: widget.headline,
                            nationalKind: widget.nationalKind,
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ),
      ),
    );
  }
}
