import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/gudgide_voice.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/journey/journey_catalog.dart';
import 'package:gudgide/features/journey/journey_models.dart';

/// Return-lane step list for one stage.
class ChapterStepPicker extends StatelessWidget {
  const ChapterStepPicker({
    super.key,
    required this.progress,
    required this.stageId,
    required this.onPickStep,
    required this.onBack,
  });

  final JourneyProgress progress;
  final String stageId;
  final ValueChanged<JourneyTaskState> onPickStep;
  final VoidCallback onBack;

  String _badge(JourneyTaskState t) {
    if (t.status == JourneyTaskStatus.needsRevision) {
      return GudgideJourneyVoice.chaptersStepRevision;
    }
    if (t.status == JourneyTaskStatus.verified ||
        t.status == JourneyTaskStatus.selfAttested) {
      return GudgideJourneyVoice.chaptersStepDone;
    }
    return GudgideJourneyVoice.chaptersStepContinue;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stage = JourneyCatalog.stageById(stageId);
    final tasks = progress.tasksForStage(stageId);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            GudgideJourneyVoice.chaptersPickStepTitle,
            style: GudGideChromeText.pageTitle(context),
          ),
          const SizedBox(height: 4),
          Text(
            'Stage ${stage.number} · ${stage.title}',
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          Text(
            GudgideJourneyVoice.chaptersPickStepBody,
            style: theme.textTheme.bodyLarge,
          ),
          const SizedBox(height: 16),
          Expanded(
            child: tasks.isEmpty
                ? Center(
                    child: Text(
                      'No steps in this stage yet.',
                      style: theme.textTheme.bodyMedium,
                    ),
                  )
                : ListView.separated(
                    itemCount: tasks.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final t = tasks[i];
                      return Material(
                        color: theme.colorScheme.surfaceContainerHighest
                            .withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(12),
                        child: ListTile(
                          title: Text(t.def.title),
                          subtitle: Text(_badge(t)),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => onPickStep(t),
                        ),
                      );
                    },
                  ),
          ),
          TextButton(
            onPressed: onBack,
            child: const Text(GudgideVoiceChrome.back),
          ),
        ],
      ),
    );
  }
}
