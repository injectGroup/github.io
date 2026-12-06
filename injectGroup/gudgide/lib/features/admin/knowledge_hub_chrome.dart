import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/widgets/app_icon.dart';

/// Shared Knowledge Hub chrome — mirrors Admin Dashboard focus + KPI tiles.
///
/// Why: Overview / Training / Library must scan like Dashboard Home (bento
/// tiles, focus band, status pills) while staying on GudGide cream/gold chrome.
abstract final class KnowledgeHubChrome {
  static const double cardRadius = 16;
  static const double sectionGap = 16;
  static const double tileGap = 12;
}

/// Full-width “Today’s focus” band with progress (Dashboard pattern).
class KnowledgeFocusCard extends StatelessWidget {
  const KnowledgeFocusCard({
    super.key,
    required this.title,
    required this.detail,
    required this.progress,
    required this.progressLabel,
    this.onTap,
    this.urgent = false,
  });

  final String title;
  final String detail;
  final double progress;
  final String progressLabel;
  final VoidCallback? onTap;
  final bool urgent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: urgent
          ? scheme.errorContainer.withValues(alpha: 0.55)
          : scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(KnowledgeHubChrome.cardRadius),
        side: BorderSide(
          color: urgent
              ? scheme.error.withValues(alpha: 0.35)
              : scheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'TODAY’S FOCUS',
                style: GudGideChromeText.sectionTitle(context),
              ),
              const SizedBox(height: 6),
              Text(
                title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(detail, style: theme.textTheme.bodyMedium),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: progress.clamp(0.0, 1.0),
                  minHeight: 8,
                  backgroundColor:
                      scheme.surfaceContainerHighest.withValues(alpha: 0.6),
                  color: urgent ? scheme.error : scheme.primary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                progressLabel,
                style: GudGideChromeText.description(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tappable KPI tile used in a Wrap bento (Dashboard `_KpiCard` twin).
class KnowledgeKpiTile extends StatelessWidget {
  const KnowledgeKpiTile({
    super.key,
    required this.width,
    required this.icon,
    required this.label,
    required this.value,
    required this.detail,
    required this.accent,
    required this.onTap,
  });

  final double width;
  final GudgideIcon icon;
  final String label;
  final String value;
  final String detail;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SizedBox(
      width: width,
      child: Material(
        color: scheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(KnowledgeHubChrome.cardRadius),
          side: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppIcon(icon, size: 20, color: accent, forceSvg: true),
                const SizedBox(height: 8),
                Text(
                  value,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(detail, style: GudGideChromeText.description(context)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact status summary tile (Training “To Do / In Progress / Completed”).
class KnowledgeStatPillCard extends StatelessWidget {
  const KnowledgeStatPillCard({
    super.key,
    required this.label,
    required this.value,
    required this.accent,
    this.onTap,
  });

  final String label;
  final String value;
  final Color accent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Expanded(
      child: Material(
        color: scheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(KnowledgeHubChrome.cardRadius),
          side: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            child: Column(
              children: [
                Text(
                  value,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: accent,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Status chip for tutorial / session rows.
class KnowledgeStatusTag extends StatelessWidget {
  const KnowledgeStatusTag({
    super.key,
    required this.label,
    required this.kind,
  });

  final String label;
  final KnowledgeStatusKind kind;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (bg, fg) = switch (kind) {
      KnowledgeStatusKind.todo => (
          scheme.secondaryContainer.withValues(alpha: 0.55),
          scheme.onSecondaryContainer,
        ),
      KnowledgeStatusKind.inProgress => (
          GudGideColors.accentCream.withValues(alpha: 0.85),
          GudGideColors.primary,
        ),
      KnowledgeStatusKind.completed => (
          GudGideColors.success.withValues(alpha: 0.16),
          GudGideColors.success,
        ),
      KnowledgeStatusKind.urgent => (
          scheme.errorContainer.withValues(alpha: 0.7),
          scheme.onErrorContainer,
        ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: fg,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}

enum KnowledgeStatusKind { todo, inProgress, completed, urgent }

/// Horizontal filter chips (All / To Do / In Progress / Completed).
class KnowledgeFilterBar extends StatelessWidget {
  const KnowledgeFilterBar({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Padding(
              padding: EdgeInsets.only(right: i == labels.length - 1 ? 0 : 8),
              child: FilterChip(
                label: Text(labels[i]),
                selected: i == selectedIndex,
                onSelected: (_) => onSelected(i),
                showCheckmark: false,
                selectedColor: scheme.primary.withValues(alpha: 0.22),
                backgroundColor:
                    scheme.surfaceContainerHighest.withValues(alpha: 0.45),
                side: BorderSide(
                  color: i == selectedIndex
                      ? scheme.primary.withValues(alpha: 0.55)
                      : scheme.outlineVariant.withValues(alpha: 0.45),
                ),
                labelStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: i == selectedIndex
                          ? scheme.primary
                          : scheme.onSurface,
                      fontWeight:
                          i == selectedIndex ? FontWeight.w700 : FontWeight.w500,
                    ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Row card for a tutorial / session item (task-list style).
class KnowledgeItemCard extends StatelessWidget {
  const KnowledgeItemCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.statusLabel,
    required this.statusKind,
    required this.onOpen,
    this.openLabel = 'Open',
    this.leadingComplete = false,
  });

  final String title;
  final String subtitle;
  final String statusLabel;
  final KnowledgeStatusKind statusKind;
  final VoidCallback onOpen;
  final String openLabel;
  final bool leadingComplete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: KnowledgeHubChrome.tileGap),
      child: Material(
        color: scheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(KnowledgeHubChrome.cardRadius),
          side: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2, right: 12),
                  child: AppIcon(
                    leadingComplete
                        ? GudgideIcon.checkCircle
                        : GudgideIcon.radioOff,
                    size: 22,
                    color: leadingComplete
                        ? GudGideColors.success
                        : scheme.onSurfaceVariant,
                    forceSvg: true,
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: GudGideChromeText.description(context),
                      ),
                      const SizedBox(height: 8),
                      KnowledgeStatusTag(
                        label: statusLabel,
                        kind: statusKind,
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: onOpen,
                  child: Text(openLabel),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
