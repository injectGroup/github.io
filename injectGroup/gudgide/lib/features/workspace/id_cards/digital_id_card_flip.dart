import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/app_haptics.dart';
import 'package:gudgide/features/workspace/id_cards/digital_id_card_models.dart';
import 'package:gudgide/features/workspace/id_cards/digital_id_card_sample.dart';
import 'package:gudgide/features/workspace/id_cards/digital_national_id_models.dart';

/// 2-face (or single-face) digital ID card flip.
///
/// Why: licences / NIN cards are plastic faces — not passport leaf books.
/// Landscape shows both faces; tap one face to fullscreen it, tap again to
/// return to the two-page spread.
class DigitalIdCardFlip extends StatefulWidget {
  const DigitalIdCardFlip({
    super.key,
    required this.country,
    required this.pages,
    required this.headline,
    this.nationalKind,
    this.initialIndex = 0,
    this.immersive = false,
    this.onPageChanged,
  });

  final DigitalIdCountry country;
  final List<DigitalIdPage> pages;
  final String headline;
  final DigitalNationalIdKind? nationalKind;
  final int initialIndex;

  /// Landscape fullscreen chrome-off parent — maximize card faces.
  final bool immersive;
  final ValueChanged<int>? onPageChanged;

  @override
  State<DigitalIdCardFlip> createState() => _DigitalIdCardFlipState();
}

class _DigitalIdCardFlipState extends State<DigitalIdCardFlip>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late int _index;

  /// Landscape only: null = two-page spread; 0/1 = that face fullscreen.
  int? _focusedFace;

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
    if (!mounted) return;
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

  Future<void> _toggleFocusedFace(int face) async {
    final next = _focusedFace == face ? null : face;
    await AppHaptics.selection();
    if (!mounted) return;
    setState(() {
      _focusedFace = next;
      if (next != null) {
        _index = next;
        _controller.value = next == 0 ? 0 : 1;
        widget.onPageChanged?.call(_index);
      }
    });
  }

  Widget _face(DigitalIdPage page) {
    return DigitalIdCardPageFace(
      country: widget.country,
      page: page,
      headline: widget.headline,
      nationalKind: widget.nationalKind,
    );
  }

  @override
  Widget build(BuildContext context) {
    // Why: foldables / Duo can be wider than tall without landscape orientation.
    final landscape = MediaQuery.sizeOf(context).width >
        MediaQuery.sizeOf(context).height;
    final pages = widget.pages;
    if (pages.isEmpty) {
      return const Center(child: Text('No pages'));
    }

    // Leaving landscape clears focused face so portrait flip stays simple.
    if (!landscape && _focusedFace != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _focusedFace != null) {
          setState(() => _focusedFace = null);
        }
      });
    }

    final pad = widget.immersive ? 4.0 : 16.0;

    // Landscape with 2 faces: two-page spread, or one focused fullscreen face.
    if (landscape && pages.length >= 2) {
      final focused = _focusedFace;
      if (focused != null) {
        final faceIndex = focused.clamp(0, pages.length - 1);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _toggleFocusedFace(faceIndex),
          child: Padding(
            padding: EdgeInsets.all(pad),
            child: Center(
              child: AspectRatio(
                aspectRatio: 1.586,
                child: _face(pages[faceIndex]),
              ),
            ),
          ),
        );
      }

      return Padding(
        padding: EdgeInsets.all(pad),
        child: Row(
          children: [
            for (var i = 0; i < 2; i++) ...[
              if (i > 0) SizedBox(width: widget.immersive ? 8 : 12),
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _toggleFocusedFace(i),
                  child: AspectRatio(
                    aspectRatio: 1.586,
                    child: _face(pages[i]),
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
      onLongPress: single
          ? null
          : () async {
              await AppHaptics.hold();
              if (!mounted) return;
              _toggle();
            },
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
          padding: EdgeInsets.all(widget.immersive ? 12 : 24),
          child: AspectRatio(
            aspectRatio: 1.586,
            child: single
                ? _face(pages.first)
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
                          child: _face(showBack ? pages[1] : pages[0]),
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
