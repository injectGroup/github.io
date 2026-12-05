import 'package:material_ui/material_ui.dart';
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
