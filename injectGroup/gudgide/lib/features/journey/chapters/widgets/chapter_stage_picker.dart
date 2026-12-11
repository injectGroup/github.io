import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/gudgide_voice.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/journey/chapters/widgets/chapter_copy_card.dart';
import 'package:gudgide/features/journey/journey_catalog.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/features/journey/journey_plan_access.dart';

/// Return-lane stage list (Overview-native rows).
class ChapterStagePicker extends StatelessWidget {
  const ChapterStagePicker({
    super.key,
    required this.progress,
    required this.isPlus,
    required this.onPickStage,
    this.onBack,
  });

  final JourneyProgress progress;
  final bool isPlus;
  final ValueChanged<String> onPickStage;
  final VoidCallback? onBack;

  String _statusLabel(JourneyStageUiStatus s) => switch (s) {
        JourneyStageUiStatus.completed => 'Completed',
        JourneyStageUiStatus.active => 'Active',
        JourneyStageUiStatus.skippedUnverified => 'Skipped',
        JourneyStageUiStatus.comingSoon => 'Coming soon',
        JourneyStageUiStatus.locked => 'Locked',
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            GudgideJourneyVoice.chaptersPickStageTitle,
            style: GudGideChromeText.pageTitle(context),
          ),
          const SizedBox(height: 8),
          Text(
            GudgideJourneyVoice.chaptersPickStageBody,
            style: theme.textTheme.bodyLarge,
          ),
          const SizedBox(height: 16),
          Expanded(
            child: ListView.separated(
              itemCount: JourneyCatalog.stages.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                final stage = JourneyCatalog.stages[i];
                final unlocked = journeyStageUnlockedFor(
                  stageId: stage.id,
                  isPlus: isPlus,
                );
                final status = effectiveJourneyStageStatus(
                  stored: progress.statusFor(stage.id),
                  stageId: stage.id,
                  isPlus: isPlus,
                );
                final enabled = unlocked &&
                    status != JourneyStageUiStatus.comingSoon &&
                    status != JourneyStageUiStatus.locked;
                return Material(
                  color: theme.colorScheme.surfaceContainerHighest
                      .withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(12),
                  child: ListTile(
                    enabled: enabled,
                    title: Text('Stage ${stage.number} · ${stage.title}'),
                    subtitle: Text(_statusLabel(status)),
                    trailing: enabled
                        ? const Icon(Icons.chevron_right)
                        : null,
                    onTap: enabled ? () => onPickStage(stage.id) : null,
                  ),
                );
              },
            ),
          ),
          if (onBack != null)
            TextButton(
              onPressed: onBack,
              child: const Text(GudgideJourneyVoice.chaptersContinue),
            ),
        ],
      ),
    );
  }
}

/// Thin welcome card that leads into [ChapterStagePicker].
class ChapterWelcomeBackCard extends StatelessWidget {
  const ChapterWelcomeBackCard({
    super.key,
    required this.onContinue,
    this.betweenStagesHint,
    this.onOverview,
  });

  final VoidCallback onContinue;
  final String? betweenStagesHint;
  final VoidCallback? onOverview;

  @override
  Widget build(BuildContext context) {
    final body = betweenStagesHint == null
        ? GudgideJourneyVoice.chaptersWelcomeBackBody
        : '${GudgideJourneyVoice.chaptersWelcomeBackBody}\n\n'
            'Coming up: $betweenStagesHint';
    return ChapterCopyCard(
      title: GudgideJourneyVoice.chaptersWelcomeBackTitle,
      body: body,
      primaryLabel: GudgideJourneyVoice.chaptersContinue,
      onPrimary: onContinue,
      secondaryLabel: GudgideJourneyVoice.switchToOverview,
      onSecondary: onOverview,
    );
  }
}
