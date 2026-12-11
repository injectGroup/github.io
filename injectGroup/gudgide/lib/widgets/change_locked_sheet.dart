import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/profile_change_policy.dart';
import 'package:gudgide/widgets/app_icon.dart';

/// Explains why a protected field cannot be edited right now, with a route to
/// support when only support can unlock it.
Future<void> showChangeLockedSheet(
  BuildContext context, {
  required String title,
  required ChangeDecision decision,
  required VoidCallback onContactSupport,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: false,
    builder: (sheetContext) {
      final scheme = Theme.of(sheetContext).colorScheme;
      final textTheme = Theme.of(sheetContext).textTheme;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  AppIcon(GudgideIcon.lock, color: scheme.primary),
                  const SizedBox(width: 10),
                  Expanded(child: Text(title, style: textTheme.titleMedium)),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                decision.reason ?? 'This field cannot be changed right now.',
                style: textTheme.bodyMedium,
              ),
              const SizedBox(height: 20),
              if (decision.needsSupport) ...[
                FilledButton(
                  onPressed: () {
                    Navigator.of(sheetContext).pop();
                    onContactSupport();
                  },
                  child: const Text('Contact support'),
                ),
                const SizedBox(height: 8),
              ],
              TextButton(
                onPressed: () => Navigator.of(sheetContext).pop(),
                child: const Text('Close'),
              ),
            ],
          ),
        ),
      );
    },
  );
}
