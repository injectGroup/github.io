import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/gudgide_voice.dart';
import 'package:gudgide/features/journey/guided/guided_session.dart';
import 'package:gudgide/features/journey/journey_catalog.dart';
import 'package:gudgide/features/journey/journey_models.dart';

void main() {
  test('GudgideJourneyVoice has no fake-progress meta copy', () {
    expect(
      GudgideJourneyVoice.betweenStagesBody.toLowerCase().contains('fake'),
      isFalse,
    );
    expect(GudgideJourneyVoice.guidedLabel, 'Guided path');
    expect(GudgideJourneyVoice.celebrationTitle, isNotEmpty);
  });

  test('Guided v2 beats: intro, stage door, open tasks, then clear', () {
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

    final beats = buildGuidedBeats(
      progress: progress,
      isPlus: true,
      includeIntro: true,
    );
    expect(beats.first, isA<GuidedIntroBeat>());
    expect(beats.any((b) => b is GuidedStageDoorBeat), isTrue);
    expect(beats.whereType<GuidedTaskBeat>().length, greaterThan(0));
    expect(beats.last, isA<GuidedStageClearBeat>());
  });

  test('Guided v2 beats: Plus lock stops before tasks', () {
    final progress = JourneyProgress(activeStageId: 'stage-2');
    progress.stageStatus['stage-2'] = JourneyStageUiStatus.active;
    final beats = buildGuidedBeats(
      progress: progress,
      isPlus: false,
      includeIntro: false,
    );
    expect(beats.length, 1);
    expect(beats.single, isA<GuidedPlusLockedBeat>());
  });

  test('Guided path progress counts verified nodes', () {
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
    ).where((d) => d.stageId == 'stage-1').take(3).toList();
    for (var i = 0; i < defs.length; i++) {
      progress.tasks.add(
        JourneyTaskState(
          id: defs[i].id,
          def: defs[i],
          status: i == 0
              ? JourneyTaskStatus.verified
              : JourneyTaskStatus.available,
        ),
      );
    }
    final path = guidedPathProgressFor(progress);
    expect(path.completedNodes, 1);
    expect(path.totalNodes, 3);
    expect(path.activeIndex, 1);
  });
}
