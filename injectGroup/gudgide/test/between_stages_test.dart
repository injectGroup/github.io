import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/features/journey/between_stages.dart';
import 'package:gudgide/features/journey/journey_catalog.dart';
import 'package:gudgide/features/journey/journey_models.dart';

void main() {
  JourneyProgress clearedStage1() {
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
          status: JourneyTaskStatus.verified,
        ),
      );
    }
    return progress;
  }

  test('Between Stages visible when in-app cleared', () {
    final state = buildBetweenStagesState(
      progress: clearedStage1(),
      relocationMilestones: {
        'tb_test': {
          'status': 'booked',
          'targetWindow': 'Next week',
          'remindAt': DateTime.now()
              .add(const Duration(days: 3))
              .toIso8601String(),
        },
      },
    );
    expect(state.visible, isTrue);
    expect(state.openAct?.milestoneKey, 'tb_test');
    expect(state.daysUntilAct, isNotNull);
  });

  test('Between Stages hidden when flag surface not cleared and no ACT', () {
    final progress = JourneyProgress(activeStageId: 'stage-1');
    progress.stageStatus['stage-1'] = JourneyStageUiStatus.active;
    final state = buildBetweenStagesState(progress: progress);
    expect(state.visible, isFalse);
  });
}
