import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../core/icons/gudgide_icons.dart';

/// Tintable monochrome Gudgide UI icon (SVG).
class AppIcon extends StatelessWidget {
  const AppIcon(
    this.icon, {
    super.key,
    this.size = 24,
    this.color,
    this.filled = false,
    this.semanticLabel,
  });

  final GudgideIcon icon;
  final double size;
  final Color? color;
  final bool filled;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final iconTheme = IconTheme.of(context);
    final resolvedColor = color ?? iconTheme.color ?? DefaultTextStyle.of(context).style.color;
    return SvgPicture.asset(
      icon.assetPath(filled: filled),
      width: size,
      height: size,
      colorFilter: resolvedColor == null
          ? null
          : ColorFilter.mode(resolvedColor, BlendMode.srcIn),
      semanticsLabel: semanticLabel,
    );
  }
}

/// Pre-colored brand / feature icon (PNG). Does not apply theme tint.
class AppBrandIcon extends StatelessWidget {
  const AppBrandIcon(
    this.icon, {
    super.key,
    this.size = 48,
    this.semanticLabel,
  });

  final GudgideBrandIcon icon;
  final double size;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      icon.assetPath,
      width: size,
      height: size,
      filterQuality: FilterQuality.medium,
      semanticLabel: semanticLabel,
      errorBuilder: (context, error, stackTrace) {
        // Why: flat SVG fallback keeps Discover/phase UI usable if a PNG is missing.
        return SvgPicture.asset(
          icon.flatSvgPath,
          width: size,
          height: size,
          semanticsLabel: semanticLabel,
        );
      },
    );
  }
}
