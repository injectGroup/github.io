import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/profile_change_policy.dart';
import 'package:gudgide/widgets/app_icon.dart';

/// One-line reminder, shown before Confirm / Save, that the field will lock or
/// start a cooldown afterwards. Renders nothing for unprotected fields.
class ChangePolicyNote extends StatelessWidget {
  const ChangePolicyNote({super.key, required this.field});

  final String field;

  @override
  Widget build(BuildContext context) {
    final warning = ProfileChangePolicy.confirmWarning(field);
    if (warning == null) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.secondaryContainer.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppIcon(GudgideIcon.lock, size: 20, color: scheme.onSecondaryContainer),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  warning,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSecondaryContainer,
                      ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
