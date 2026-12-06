import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/typography.dart';

/// Holding-hands companion mark + lowercase **gudgide** wordmark.
///
/// Why: product mark is icon + name together. Filled black/white assets are
/// chosen by theme brightness so the holding gesture stays a solid silhouette.
///
/// [BrandMarkLayout.stacked] places a medium Outfit wordmark under the mark
/// (launch lockup). [BrandMarkLayout.horizontal] keeps the compact header row.
enum BrandMarkLayout { horizontal, stacked }

class GudGideBrandMark extends StatelessWidget {
  const GudGideBrandMark({
    super.key,
    this.logoSize = 36,
    this.showWordmark = true,
    this.subtitle,
    this.compact = false,
    this.layout = BrandMarkLayout.horizontal,
  });

  final double logoSize;
  final bool showWordmark;
  final String? subtitle;
  final bool compact;
  final BrandMarkLayout layout;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    // Why: solid filled black/white assets — pick by brightness instead of
    // ColorFilter so the fill silhouette stays crisp (no outline tint quirks).
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final logoPath =
        isDark ? GudGideLegal.logoAssetWhite : GudGideLegal.logoAssetBlack;
    // Why: when the wordmark text is visible, the glyph is decorative —
    // avoid a redundant "gudgide logo" announcement next to the name.
    // SizedBox clamps the 1096² asset so CanvasKit cannot expand past logoSize.
    final logo = SizedBox(
      width: logoSize,
      height: logoSize,
      child: Image.asset(
        logoPath,
        width: logoSize,
        height: logoSize,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        excludeFromSemantics: showWordmark,
        semanticLabel: showWordmark ? null : '${GudGideLegal.brand} logo',
      ),
    );

    if (!showWordmark) return logo;

    final isStacked = layout == BrandMarkLayout.stacked;
    // Why: medium (w500) is the brand wordmark weight — thin was fragile at
    // chrome sizes; theme title styles are semibold and fight the lockup.
    final wordmark = Text(
      GudGideLegal.brand,
      textAlign: isStacked ? TextAlign.center : TextAlign.start,
      style: GudGideTypography.display(
        fontSize: compact ? 22 : 28,
        fontWeight: FontWeight.w500,
        letterSpacing: isStacked ? 3.2 : 0.6,
        height: 1.1,
        color: scheme.onSurface,
      ),
    );

    if (isStacked) {
      // Why: wordmark Text is the accessible name; logo stays decorative.
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          logo,
          SizedBox(height: compact ? 8 : 12),
          wordmark,
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(
              subtitle!,
              textAlign: TextAlign.center,
              style: textTheme.bodySmall,
            ),
          ],
        ],
      );
    }

    if (subtitle == null) {
      // Why: no Flexible — mainAxisSize.min + Flexible was letting the mark
      // expand and the wordmark drop under on Flutter web (looked “stacked”).
      return Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          logo,
          SizedBox(width: compact ? 8 : 10),
          wordmark,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        logo,
        SizedBox(width: compact ? 8 : 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              wordmark,
              const SizedBox(height: 2),
              Text(subtitle!, style: textTheme.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}

/// Brand beat: open hands slide into a clasp, then **gudgide** fades in at
/// medium weight.
///
/// Why: cold start should read as companionship forming — not a cut logo
/// sliding shut. Separate left/right hand art approaches on a diagonal, then
/// crossfades to the clasped handshake mark so the settle frame matches the
/// brand logo.
class GudGideAnimatedLaunchBrandMark extends StatefulWidget {
  const GudGideAnimatedLaunchBrandMark({
    super.key,
    this.logoSize = 56,
    this.forceWhite = false,
    this.centered = false,
    this.wordmarkColor,
    this.wordmarkFontSize = 22,
    this.onComplete,
  });

  final double logoSize;

  /// Why: gold cold-start field needs the white outline regardless of theme.
  final bool forceWhite;

  /// Stack the mark and wordmark on the horizontal center (boot splash).
  final bool centered;

  /// Defaults to theme [ColorScheme.onSurface] when null.
  final Color? wordmarkColor;

  final double wordmarkFontSize;

  /// Fired once when the sequence reaches the end (or immediately if
  /// reduced-motion jumps to the final frame).
  final VoidCallback? onComplete;

  @override
  State<GudGideAnimatedLaunchBrandMark> createState() =>
      _GudGideAnimatedLaunchBrandMarkState();
}

class _GudGideAnimatedLaunchBrandMarkState
    extends State<GudGideAnimatedLaunchBrandMark>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _motionBound = false;
  bool _completedNotified = false;

  /// Slightly longer than the old split-slide so the clasp beat can read.
  static const _duration = Duration(milliseconds: 1600);

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: _duration,
    )..addStatusListener(_onStatus);
  }

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || _completedNotified) return;
    _completedNotified = true;
    widget.onComplete?.call();
  }

  void _notifyCompleteIfSettled() {
    if (_completedNotified || _controller.status != AnimationStatus.completed) {
      return;
    }
    _completedNotified = true;
    widget.onComplete?.call();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_motionBound) return;
    _motionBound = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
      // Why: status listener may not re-fire when jumping to 1 after listen.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _notifyCompleteIfSettled();
      });
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller
      ..removeStatusListener(_onStatus)
      ..dispose();
    super.dispose();
  }

  Widget _strokeMark(String asset, double size) {
    // Why: launch PNGs are white-on-transparent; tint black on light fields.
    final image = Image.asset(
      asset,
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      excludeFromSemantics: true,
    );
    if (widget.forceWhite) return image;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (isDark) return image;
    return ColorFiltered(
      colorFilter: const ColorFilter.mode(Colors.black, BlendMode.srcIn),
      child: image,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final size = widget.logoSize;
    final wordmarkColor = widget.wordmarkColor ?? scheme.onSurface;

    // Approach → clasp crossfade → wordmark.
    final approachCurve = CurvedAnimation(
      parent: _controller,
      curve: reduceMotion
          ? Curves.linear
          : const Interval(0, 0.52, curve: Curves.easeOutCubic),
    );
    final claspCurve = CurvedAnimation(
      parent: _controller,
      curve: reduceMotion
          ? Curves.linear
          : const Interval(0.38, 0.62, curve: Curves.easeInOutCubic),
    );
    final wordmarkCurve = CurvedAnimation(
      parent: _controller,
      curve: reduceMotion
          ? Curves.linear
          : const Interval(0.58, 1, curve: Curves.easeOutCubic),
    );

    // Why: arms live in top corners of the art — start further out on that
    // diagonal so the motion reads as hands reaching in, not a logo split.
    final leftSlide = Tween<Offset>(
      begin: reduceMotion ? Offset.zero : const Offset(-0.34, -0.18),
      end: Offset.zero,
    ).animate(approachCurve);
    final rightSlide = Tween<Offset>(
      begin: reduceMotion ? Offset.zero : const Offset(0.34, -0.18),
      end: Offset.zero,
    ).animate(approachCurve);
    // Why: RotationTransition uses turns (1 = 360°) — a few hundredths reads
    // as a natural wrist settle without looking spinny.
    final leftTilt = Tween<double>(
      begin: reduceMotion ? 0 : -0.035,
      end: 0,
    ).animate(approachCurve);
    final rightTilt = Tween<double>(
      begin: reduceMotion ? 0 : 0.035,
      end: 0,
    ).animate(approachCurve);

    // Open hands fade out as the clasped logo fades in (finger interlock).
    final openOpacity = Tween<double>(begin: 1, end: 0).animate(claspCurve);
    final claspedOpacity = Tween<double>(
      begin: reduceMotion ? 1 : 0,
      end: 1,
    ).animate(claspCurve);

    Widget openHand({
      required String asset,
      required Animation<Offset> slide,
      required Animation<double> tilt,
    }) {
      return FadeTransition(
        opacity: openOpacity,
        child: SlideTransition(
          position: slide,
          child: RotationTransition(
            turns: tilt,
            child: _strokeMark(asset, size),
          ),
        ),
      );
    }

    return Semantics(
      label: GudGideLegal.brand,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: widget.centered
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: size,
            height: size,
            child: OverflowBox(
              maxWidth: size * 2.1,
              maxHeight: size * 1.8,
              alignment: Alignment.center,
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  openHand(
                    asset: GudGideLegal.launchHandLeft,
                    slide: leftSlide,
                    tilt: leftTilt,
                  ),
                  openHand(
                    asset: GudGideLegal.launchHandRight,
                    slide: rightSlide,
                    tilt: rightTilt,
                  ),
                  FadeTransition(
                    opacity: claspedOpacity,
                    child: _strokeMark(GudGideLegal.launchHandsClasped, size),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          FadeTransition(
            opacity: wordmarkCurve,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: reduceMotion ? Offset.zero : const Offset(0, 0.18),
                end: Offset.zero,
              ).animate(wordmarkCurve),
              child: Text(
                GudGideLegal.brand,
                textAlign:
                    widget.centered ? TextAlign.center : TextAlign.start,
                style: GudGideTypography.display(
                  fontSize: widget.wordmarkFontSize,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.6,
                  height: 1.1,
                  color: wordmarkColor,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
