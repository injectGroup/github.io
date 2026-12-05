import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/services/reputation_scoring.dart';
import 'package:gudgide/widgets/honour_badge_visual.dart';

/// Visual face for a Badges of honour medal — distinct 3D sticker per achievement.
///
/// Why: honour collections read as unique clay medals (shape + motif + mark),
/// not as one shared PNG with only a text chip difference.
class HonourBadgeTile extends StatelessWidget {
  const HonourBadgeTile({
    super.key,
    required this.badge,
    this.size = 88,
    this.onTap,
    this.applyRestTilt = true,
  });

  final BadgeDefinition badge;
  final double size;
  final VoidCallback? onTap;

  /// When false, parent animations own rotation (celebration unlock).
  final bool applyRestTilt;

  @override
  Widget build(BuildContext context) {
    final face = honourBadgeFace(badge.id);

    final tile = Semantics(
      label: face.semanticLabel,
      button: onTap != null,
      child: HonourBadgeArt(
        badge: badge,
        size: size,
        applyRestTilt: applyRestTilt,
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

/// One honour medal in a labelled card (icon → name → earned status).
///
/// Why: reference badge galleries put captions under the art so members can
/// scan what they earned without long-press tooltips.
class HonourBadgeCard extends StatelessWidget {
  const HonourBadgeCard({
    super.key,
    required this.badge,
    this.artSize = 72,
    this.onTap,
  });

  final BadgeDefinition badge;
  final double artSize;
  final VoidCallback? onTap;

  String get _title {
    final face = honourBadgeFace(badge.id);
    final label = badge.label.trim();
    if (label.isNotEmpty && label != badge.id) return label;
    return face.semanticLabel;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final title = _title;

    final body = Padding(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: HonourBadgeTile(
              badge: badge,
              size: artSize,
              applyRestTilt: true,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              height: 1.2,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.check_circle_rounded,
                size: 14,
                color: GudGideColors.success,
              ),
              const SizedBox(width: 4),
              Text(
                'Earned',
                style: textTheme.labelSmall?.copyWith(
                  color: GudGideColors.success,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );

    final card = Material(
      color: scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? body
          : InkWell(onTap: onTap, child: body),
    );

    return Semantics(
      label: '$title, earned',
      button: onTap != null,
      child: card,
    );
  }
}

/// Grid of honour medal cards for Progress Card / member card.
///
/// Medals are grouped into Stage / Lifetime / Community shelves so mixed
/// collections stay scannable (see [groupHonourBadges]).
class HonourBadgesCollection extends StatelessWidget {
  const HonourBadgesCollection({
    super.key,
    required this.badges,
    this.tileSize = 72,
    this.emptyLabel =
        'Finish a Journey stage to earn your first Badge of honour.',
  });

  final List<BadgeDefinition> badges;

  /// Art size inside each card (card width is layout-driven).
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

    final groups = groupHonourBadges(badges);
    // One mixed category: skip redundant section chrome.
    final showSectionLabels = groups.length > 1;

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW = constraints.maxWidth;
        // Two columns when wide enough; one column on very narrow panes.
        final columns = maxW >= 280 ? 2 : 1;
        const gap = 12.0;
        final cardW = columns == 1 ? maxW : (maxW - gap) / 2;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < groups.length; i++) ...[
              if (i > 0) const SizedBox(height: 16),
              if (showSectionLabels) ...[
                Text(
                  groups[i].label,
                  style: textTheme.labelLarge?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                  ),
                ),
                const SizedBox(height: 10),
              ],
              Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final b in groups[i].badges)
                    SizedBox(
                      width: cardW,
                      child: HonourBadgeCard(
                        badge: b,
                        artSize: tileSize,
                      ),
                    ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}
