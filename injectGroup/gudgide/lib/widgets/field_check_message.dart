import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/input_validators.dart';
import 'package:gudgide/widgets/app_icon.dart';

/// Status line under a multi-cell input (phone, NIN, passport, ID).
///
/// [inProgress] marks "still typing" so a half-entered number reads as guidance
/// instead of an error; only a complete-but-wrong value turns red.
class FieldCheckMessage extends StatelessWidget {
  const FieldCheckMessage({
    super.key,
    required this.check,
    this.inProgress = false,
  });

  final FieldCheck check;
  final bool inProgress;

  @override
  Widget build(BuildContext context) {
    final message = check.message;
    if (check.status == FieldCheckStatus.neutral || message == null) {
      return const SizedBox.shrink();
    }
    final scheme = Theme.of(context).colorScheme;
    final isError = check.isError && !inProgress;
    final color = check.isOk
        ? scheme.primary
        : isError
            ? scheme.error
            : scheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Semantics(
        liveRegion: true,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (check.isOk)
              Padding(
                padding: const EdgeInsets.only(right: 6, top: 1),
                child: AppIcon(
                  GudgideIcon.checkCircle,
                  filled: true,
                  size: 16,
                  color: color,
                ),
              )
            else if (isError)
              Padding(
                padding: const EdgeInsets.only(right: 6, top: 1),
                child: AppIcon(GudgideIcon.error, size: 16, color: color),
              ),
            Expanded(
              child: Text(
                message,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: color,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
