import 'dart:ui';

import 'package:flutter/material.dart';

import '../platform/liquid_glass_platform.dart';
import '../theme/liquid_glass_style.dart';
import '../theme/liquid_glass_theme.dart';
import 'liquid_glass_surface.dart';

export '../platform/liquid_glass_platform.dart' show GlassTier;

/// A surface that renders Apple's native Liquid Glass on iOS 26+ and a
/// frosted / solid fallback everywhere else — **without changing [child]**.
///
/// Use this (or [LiquidGlassContainer]) to put glass behind your existing
/// UI. Layout, icons, and selection chrome stay yours.
///
/// On the native tier the glass view is never clipped, faded, or recreated
/// here: UIKit rounds its corners, [child] is clipped on its own, and the
/// fallback surface paints until the native view exists, so there is no
/// empty frame on first build, route pushes, or theme changes.
///
/// Don't wrap it in [Opacity], [AnimatedOpacity], [FadeTransition], or a
/// Flutter clip either: UIKit can't render glass under a parent with alpha
/// below 1 or a mask. Show and hide glass with `LiquidGlassVisibility`.
class AdaptiveGlassSurface extends StatefulWidget {
  const AdaptiveGlassSurface({
    required this.child,
    this.borderRadius = 32,
    this.style = LiquidGlassStyle.defaultStyle,
    this.forceTier,
    super.key,
  });

  final Widget child;
  final double borderRadius;

  /// Appearance configuration for all tiers.
  final LiquidGlassStyle style;

  /// Overrides automatic tier selection. Useful for testing/screenshots.
  final GlassTier? forceTier;

  @override
  State<AdaptiveGlassSurface> createState() => _AdaptiveGlassSurfaceState();
}

class _AdaptiveGlassSurfaceState extends State<AdaptiveGlassSurface> {
  bool _nativeReady = false;

  void _onNativeCreated() {
    if (mounted && !_nativeReady) setState(() => _nativeReady = true);
  }

  @override
  Widget build(BuildContext context) {
    final tier = widget.forceTier ?? LiquidGlassPlatform.resolveTier();
    // Surfaces don't use the Impeller nav droplet. Map [GlassTier.liquid]
    // to native glass when available, else the non-native fallback.
    final useNative =
        tier == GlassTier.native ||
        (tier == GlassTier.liquid && LiquidGlassPlatform.supportsNativeGlass);

    if (!useNative) {
      _nativeReady = false;
      return _FallbackGlass(
        borderRadius: widget.borderRadius,
        style: widget.style,
        child: widget.child,
      );
    }

    return Stack(
      alignment: Alignment.center,
      children: [
        // Keyed, fixed slots: dropping the placeholder must never make the
        // Stack re-inflate (and so recreate) the native view.
        Positioned.fill(
          key: const ValueKey<String>('placeholder'),
          child: _nativeReady
              ? const SizedBox.shrink()
              : _FallbackGlass(
                  borderRadius: widget.borderRadius,
                  style: widget.style,
                ),
        ),
        Positioned.fill(
          key: const ValueKey<String>('native'),
          child: LiquidGlassSurface(
            borderRadius: widget.borderRadius,
            style: widget.style,
            onCreated: _onNativeCreated,
          ),
        ),
        // Clipping a sibling doesn't mask the native view.
        ClipRRect(
          borderRadius: BorderRadius.circular(widget.borderRadius),
          child: widget.child,
        ),
      ],
    );
  }
}

/// The non-native surface: frosted glass (a translucent tint over a blur,
/// with a hairline border and top highlight) or a solid fill.
class _FallbackGlass extends StatelessWidget {
  const _FallbackGlass({
    required this.borderRadius,
    required this.style,
    this.child,
  });

  final double borderRadius;
  final LiquidGlassStyle style;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);

    if (!style.frostedFallback) {
      return ClipRRect(
        borderRadius: radius,
        child: ColoredBox(
          color: style.resolvePlainColor(context),
          child: child,
        ),
      );
    }

    final brightness = style.resolveBrightness(context);
    final theme = LiquidGlassTheme.of(context);
    final base = style.plainColor ?? theme.fallbackTint(brightness);
    final tint = base.withValues(
      alpha: (base.a * style.frostedTintOpacity).clamp(0.0, 1.0),
    );
    final borderWidth =
        style.frostedBorderWidth ?? 1 / MediaQuery.devicePixelRatioOf(context);
    final highlight = theme.fallbackHighlight(brightness);

    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: style.frostedBlurSigma,
          sigmaY: style.frostedBlurSigma,
        ),
        child: ColoredBox(
          color: tint,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              border: borderWidth > 0
                  ? Border.all(
                      color: theme.fallbackBorder(brightness),
                      width: borderWidth,
                    )
                  : null,
              gradient: style.frostedHighlight
                  ? LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [highlight, highlight.withValues(alpha: 0)],
                      stops: const [0, 0.5],
                    )
                  : null,
            ),
            child: child ?? const SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}
