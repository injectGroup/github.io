import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/core/app_nav_catalog.dart';
import 'package:gudgide/core/app_nav_scope.dart';

/// Tappable in-app deep links from AI replies (mirrors citation steps UX).
class AppActionChips extends StatelessWidget {
  const AppActionChips({
    super.key,
    required this.actions,
    this.color,
  });

  /// Each map: `target` (catalog id) and optional `label`.
  final List<Map<String, String>> actions;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    if (actions.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final fg = color ?? scheme.onSurface;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Open in gudgide',
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: fg,
                fontWeight: FontWeight.w600,
              ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final action in actions)
              _chip(context, action, scheme, fg),
          ],
        ),
      ],
    );
  }

  Widget _chip(
    BuildContext context,
    Map<String, String> action,
    ColorScheme scheme,
    Color fg,
  ) {
    final target = (action['target'] ?? '').trim();
    final entry = AppNavCatalog.byId(target);
    final label = (action['label'] ?? '').trim().isNotEmpty
        ? action['label']!.trim()
        : (entry?.actionLabel ?? target);
    if (target.isEmpty) return const SizedBox.shrink();

    return ActionChip(
      avatar: AppIcon(GudgideIcon.openInNew, size: 16, color: scheme.primary),
      label: Text(label),
      onPressed: () => openAppNavTarget(context, target),
      side: BorderSide(color: fg.withValues(alpha: 0.35)),
    );
  }
}
