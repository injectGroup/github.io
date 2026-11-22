import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

/// A soft top edge for content scrolling under a transparent header, like
/// the iOS 26 scroll-edge effect: content blurs progressively and fades
/// into the page background as it nears the status bar and app bar.
///
/// Stack it above the scroll view and below the header:
///
/// ```dart
/// Stack(
///   children: [
///     ListView(padding: EdgeInsets.only(top: headerHeight), children: ...),
///     const LiquidGlassScrollEdgeEffect(),
///     const MyGlassHeader(),
///   ],
/// )
/// ```
///
/// The effect is drawn by Flutter, so native glass controls above it
/// sample the blurred result. Flutter can't blur UIKit views, so native
/// glass inside the scrolling content stays sharp as it passes underneath,
/// and the effect must never be placed above native glass.
class LiquidGlassScrollEdgeEffect extends StatelessWidget {
  const LiquidGlassScrollEdgeEffect({
    this.height,
    this.color,
    this.fadeOpacity = 0.85,
    this.blurSigma = 6,
    this.blurSteps = 3,
    super.key,
  });

  /// Height of the effect; defaults to the top safe area plus
  /// [kToolbarHeight].
  final double? height;

  /// Color the content fades into; defaults to the theme's scaffold
  /// background.
  final Color? color;

  /// Opacity of [color] at the top edge, easing to 0 at the bottom.
  final double fadeOpacity;

  /// Blur at the top edge, easing to none further down. 0 disables it.
  final double blurSigma;

  /// Stacked blur bands approximating the progressive blur. More bands give
  /// smoother steps and cost more GPU time.
  final int blurSteps;

  /// Fraction of [height], from the top, covered by blur bands. The fade
  /// continues below it and hides the lowest band's edge.
  static const double _blurExtent = 0.7;

  @override
  Widget build(BuildContext context) {
    final extent = height ?? MediaQuery.paddingOf(context).top + kToolbarHeight;
    final fade = color ?? Theme.of(context).scaffoldBackgroundColor;

    // Band i covers the top (steps - i) / steps of the blurred region, so
    // blurs stack toward the edge. Gaussian variances add: per-band sigma
    // is blurSigma / sqrt(steps), reaching blurSigma where all overlap.
    final bandSigma = blurSteps > 0 ? blurSigma / math.sqrt(blurSteps) : 0.0;

    return IgnorePointer(
      child: SizedBox(
        height: extent,
        width: double.infinity,
        child: Stack(
          children: [
            if (bandSigma > 0)
              for (var i = 0; i < blurSteps; i++)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: extent * _blurExtent * (blurSteps - i) / blurSteps,
                  child: ClipRect(
                    child: BackdropFilter(
                      filter: ImageFilter.blur(
                        sigmaX: bandSigma,
                        sigmaY: bandSigma,
                      ),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      fade.withValues(alpha: fade.a * fadeOpacity),
                      fade.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
