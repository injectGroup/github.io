import 'package:flutter/material.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/typography.dart';

/// Holding-hands companion mark + lowercase **gudgide** wordmark.
///
/// Why: product mark is icon + name together. Filled black/white assets are
/// chosen by theme brightness so the holding gesture stays a solid silhouette.
///
/// [BrandMarkLayout.stacked] places a thin Outfit wordmark under the mark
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
    final logo = Image.asset(
      logoPath,
      width: logoSize,
      height: logoSize,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      excludeFromSemantics: showWordmark,
      semanticLabel: showWordmark ? null : '${GudGideLegal.brand} logo',
    );

    if (!showWordmark) return logo;

    final isStacked = layout == BrandMarkLayout.stacked;
    final wordmark = Text(
      GudGideLegal.brand,
      textAlign: isStacked ? TextAlign.center : TextAlign.start,
      style: isStacked
          ? GudGideTypography.display(
              fontSize: compact ? 22 : 28,
              fontWeight: FontWeight.w200,
              letterSpacing: 3.2,
              height: 1.1,
              color: scheme.onSurface,
            )
          : (compact ? textTheme.titleLarge : textTheme.headlineMedium),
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
