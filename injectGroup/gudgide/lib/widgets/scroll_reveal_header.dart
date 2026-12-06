import 'package:material_ui/material_ui.dart';

/// Decides when a floating sheet header should overlay after the in-flow
/// header has scrolled away.
///
/// Why: permanently pinning Back/Close feels sticky and wrong; members still
/// need a quick exit when they reverse-scroll on a long page. Reveal on scroll
/// **up** (pixels decreasing); hide again when scrolling down or when the
/// in-flow header is back on screen.
class ScrollRevealHeaderPolicy {
  ScrollRevealHeaderPolicy({
    this.headerExtent = 64,
    this.directionThreshold = 2,
  });

  /// Approximate height of the in-flow header; update after layout when known.
  double headerExtent;

  /// Ignore tiny deltas so rubber-band / trackpad noise does not flicker.
  final double directionThreshold;

  bool overlayVisible = false;

  /// Apply a scroll update. Returns true when [overlayVisible] changed.
  bool handleScrollUpdate({
    required double pixels,
    required double scrollDelta,
  }) {
    final pastHeader = pixels > headerExtent;
    if (!pastHeader) {
      if (!overlayVisible) return false;
      overlayVisible = false;
      return true;
    }
    // scrollDelta < 0 → scrolling toward top (up) → show overlay
    if (scrollDelta < -directionThreshold) {
      if (overlayVisible) return false;
      overlayVisible = true;
      return true;
    }
    // scrollDelta > 0 → scrolling down the page → hide overlay
    if (scrollDelta > directionThreshold) {
      if (!overlayVisible) return false;
      overlayVisible = false;
      return true;
    }
    return false;
  }
}

/// Scroll body whose [header] leaves with the page and floats back on scroll-up.
class ScrollRevealHeaderBody extends StatefulWidget {
  const ScrollRevealHeaderBody({
    super.key,
    required this.header,
    required this.child,
    this.padding,
    this.physics,
    this.controller,
  });

  /// Built twice when the overlay is visible (in-flow + floating). Keep cheap.
  final Widget header;
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final ScrollPhysics? physics;
  final ScrollController? controller;

  @override
  State<ScrollRevealHeaderBody> createState() => _ScrollRevealHeaderBodyState();
}

class _ScrollRevealHeaderBodyState extends State<ScrollRevealHeaderBody> {
  final _policy = ScrollRevealHeaderPolicy();
  final _headerKey = GlobalKey();

  void _measureHeader() {
    final box = _headerKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final h = box.size.height;
    if ((h - _policy.headerExtent).abs() < 0.5) return;
    _policy.headerExtent = h;
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical) return false;
    if (notification is ScrollUpdateNotification) {
      final delta = notification.scrollDelta;
      if (delta == null) return false;
      final changed = _policy.handleScrollUpdate(
        pixels: notification.metrics.pixels,
        scrollDelta: delta,
      );
      if (changed && mounted) setState(() {});
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _measureHeader();
    });

    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 180);
    final showOverlay = _policy.overlayVisible;
    final scheme = Theme.of(context).colorScheme;

    return Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        NotificationListener<ScrollNotification>(
          onNotification: _onScroll,
          child: SingleChildScrollView(
            controller: widget.controller,
            physics: widget.physics,
            padding: widget.padding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                KeyedSubtree(key: _headerKey, child: widget.header),
                widget.child,
              ],
            ),
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: IgnorePointer(
            ignoring: !showOverlay,
            child: AnimatedSlide(
              duration: duration,
              curve: Curves.easeOutCubic,
              offset: showOverlay ? Offset.zero : const Offset(0, -1),
              child: AnimatedOpacity(
                duration: duration,
                opacity: showOverlay ? 1 : 0,
                child: Material(
                  // Why: floating exit chrome needs a solid read over chat text.
                  color: scheme.surface.withValues(alpha: 0.94),
                  elevation: showOverlay ? 1 : 0,
                  shadowColor: scheme.shadow.withValues(alpha: 0.2),
                  child: widget.header,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
