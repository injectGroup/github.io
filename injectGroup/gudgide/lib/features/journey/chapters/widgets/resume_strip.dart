import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/gudgide_voice.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';

/// Overview “Continue Chapters” strip (JRN-002).
class ChaptersResumeStrip extends StatelessWidget {
  const ChaptersResumeStrip({
    super.key,
    required this.label,
    required this.onContinue,
  });

  final String label;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: scheme.primaryContainer.withValues(alpha: 0.45),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onContinue,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          child: Row(
            children: [
              AppIcon(
                GudgideIcon.navJourney,
                forceSvg: true,
                color: scheme.onPrimaryContainer,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      GudgideJourneyVoice.guidedLabel,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: scheme.onPrimaryContainer,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      label,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: onContinue,
                child: const Text(GudgideJourneyVoice.chaptersContinue),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
