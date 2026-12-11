import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/gudgide_voice.dart';
import 'package:gudgide/features/journey/journey_catalog.dart';
import 'package:gudgide/features/journey/journey_guided_flow.dart';
import 'package:gudgide/features/journey/journey_models.dart';

void main() {
  test('GudgideJourneyVoice has no fake-progress meta copy', () {
    expect(
      GudgideJourneyVoice.betweenStagesBody.toLowerCase().contains('fake'),
      isFalse,
    );
    expect(GudgideJourneyVoice.guidedLabel, 'Guided path');
  });

  test('Guided beats: intro, stage door, open tasks, then clear', () {
    final progress = JourneyProgress(
      pathway: MigrationPathway.students,
      corridor: Corridor.nigeria,
      activeStageId: 'stage-1',
    );
    progress.stageStatus['stage-1'] = JourneyStageUiStatus.active;
    final defs = JourneyCatalog.tasksFor(
      pathway: MigrationPathway.students,
      corridor: Corridor.nigeria,
      destinationCountry: 'GB',
    ).where((d) => d.stageId == 'stage-1').toList();
    for (final def in defs) {
      if (def.kind == JourneyTaskKind.advisorCheckpoint) continue;
      progress.tasks.add(
        JourneyTaskState(
          id: def.id,
          def: def,
          status: JourneyTaskStatus.available,
        ),
      );
    }

    final beats = buildJourneyGuidedBeats(
      progress: progress,
      isPlus: true,
      includeIntro: true,
    );
    expect(beats.first.kind, JourneyGuidedBeatKind.intro);
    expect(
      beats.any((b) => b.kind == JourneyGuidedBeatKind.stageDoor),
      isTrue,
    );
    expect(
      beats.where((b) => b.kind == JourneyGuidedBeatKind.task).length,
      greaterThan(0),
    );
    expect(beats.last.kind, JourneyGuidedBeatKind.stageClear);
  });

  test('Guided beats: Plus lock stops before tasks', () {
    final progress = JourneyProgress(activeStageId: 'stage-2');
    progress.stageStatus['stage-2'] = JourneyStageUiStatus.active;
    final beats = buildJourneyGuidedBeats(
      progress: progress,
      isPlus: false,
      includeIntro: false,
    );
    expect(beats.length, 1);
    expect(beats.single.kind, JourneyGuidedBeatKind.plusLocked);
  });
}
