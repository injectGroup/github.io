import 'package:flutter/material.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/services/reputation_scoring.dart';
import 'package:gudgide/widgets/app_icon.dart';

/// Visual face for a Badges of honour medal — 3D brand art with a mark inside.
///
/// Why: honour collections read as medals (number/glyph on the badge), not as
/// text chips like “Journey · Stage 1 complete”.
class HonourBadgeTile extends StatelessWidget {
  const HonourBadgeTile({
    super.key,
    required this.badge,
    this.size = 88,
    this.onTap,
  });

  final BadgeDefinition badge;
  final double size;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final face = honourBadgeFace(badge.id);
    final scheme = Theme.of(context).colorScheme;
    final markSize = size * (face.mark.length > 1 ? 0.28 : 0.36);

    final tile = Semantics(
      label: face.semanticLabel,
      button: onTap != null,
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            AppBrandIcon(
              GudgideBrandIcon.badgeMedal,
              size: size,
              semanticLabel: face.semanticLabel,
            ),
            // Why: ribbon + stand pull the disc below the square mid-point;
            // Alignment.center left numbers high in the rim. Bias into the
            // recessed gold face (~60% down the asset).
            Align(
              alignment: const Alignment(0, 0.28),
              child: Text(
                face.mark,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: markSize,
                  fontWeight: FontWeight.w800,
                  height: 1,
                  letterSpacing: face.mark.length > 1 ? -0.5 : 0,
                  color: GudGideColors.primary,
                  shadows: [
                    Shadow(
                      color: scheme.surface.withValues(alpha: 0.9),
                      blurRadius: 6,
                    ),
                    Shadow(
                      color: Colors.black.withValues(alpha: 0.25),
                      offset: const Offset(0, 1),
                      blurRadius: 2,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );

    if (onTap == null) return tile;
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: tile,
    );
  }
}

/// Wrap of honour medals for Progress Card / member card.
class HonourBadgesCollection extends StatelessWidget {
  const HonourBadgesCollection({
    super.key,
    required this.badges,
    this.tileSize = 88,
    this.emptyLabel =
        'Finish a Journey stage to earn your first Badge of honour.',
  });

  final List<BadgeDefinition> badges;
  final double tileSize;
  final String emptyLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    if (badges.isEmpty) {
      return Text(
        emptyLabel,
        style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
      );
    }

    return Wrap(
      spacing: 14,
      runSpacing: 14,
      children: [
        for (final b in badges)
          Tooltip(
            message: honourBadgeFace(b.id).semanticLabel,
            child: HonourBadgeTile(badge: b, size: tileSize),
          ),
      ],
    );
  }
}
