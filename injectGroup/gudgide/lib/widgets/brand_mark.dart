import 'package:flutter/material.dart';
import 'package:gudgide/core/constants.dart';

/// Handshake icon + lowercase **gudgide** wordmark (display type).
///
/// Why: product mark is icon + name together; tint the monochrome asset with
/// [ColorScheme.onSurface] so it reads on light and dark themes.
class GudGideBrandMark extends StatelessWidget {
  const GudGideBrandMark({
    super.key,
    this.logoSize = 36,
    this.showWordmark = true,
    this.subtitle,
    this.compact = false,
  });

  final double logoSize;
  final bool showWordmark;
  final String? subtitle;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final logo = ColorFiltered(
      colorFilter: ColorFilter.mode(scheme.onSurface, BlendMode.srcIn),
      child: Image.asset(
        GudGideLegal.logoAsset,
        width: logoSize,
        height: logoSize,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        semanticLabel: '${GudGideLegal.brand} logo',
      ),
    );

    if (!showWordmark) return logo;

    final wordmark = Text(
      GudGideLegal.brand,
      style: compact
          ? textTheme.titleLarge
          : textTheme.headlineMedium,
    );

    if (subtitle == null) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          logo,
          SizedBox(width: compact ? 8 : 10),
          Flexible(child: wordmark),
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
