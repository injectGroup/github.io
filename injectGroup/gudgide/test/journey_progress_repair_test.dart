import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/journey/journey_catalog.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/features/journey/journey_progress_repair.dart';

void main() {
  test('demotes fake Completed stages when tasks are still locked', () {
    final stage1Tasks = JourneyCatalog.tasksFor(pathway: null)
        .where((t) => t.stageId == 'stage-1')
        .take(2)
        .toList();
    final stage2Def = JourneyCatalog.tasksFor(pathway: null)
        .firstWhere((t) => t.stageId == 'stage-2');
    final stage3Def = JourneyCatalog.tasksFor(pathway: null)
        .firstWhere((t) => t.stageId == 'stage-3');

    final progress = JourneyProgress(
      activeStageId: 'stage-1',
      entryStageId: 'stage-1',
      arrivedAt: DateTime.now(),
      stageStatus: {
        'stage-1': JourneyStageUiStatus.completed,
        'stage-2': JourneyStageUiStatus.completed,
        'stage-3': JourneyStageUiStatus.completed,
        'stage-4': JourneyStageUiStatus.locked,
      },
      tasks: [
        JourneyTaskState(
          id: stage1Tasks[0].id,
          def: stage1Tasks[0],
          status: JourneyTaskStatus.verified,
        ),
        JourneyTaskState(
          id: stage1Tasks[1].id,
          def: stage1Tasks[1],
          status: JourneyTaskStatus.locked,
        ),
        JourneyTaskState(
          id: stage2Def.id,
          def: stage2Def,
          status: JourneyTaskStatus.locked,
        ),
        JourneyTaskState(
          id: stage3Def.id,
          def: stage3Def,
          status: JourneyTaskStatus.locked,
        ),
      ],
    );

    final mutated = repairJourneyStageStatuses(progress, isPlus: true);

    expect(mutated, isTrue);
    expect(progress.arrivedAt, isNull);
    expect(progress.statusFor('stage-1'), JourneyStageUiStatus.active);
    expect(progress.statusFor('stage-2'), JourneyStageUiStatus.locked);
    expect(progress.statusFor('stage-3'), JourneyStageUiStatus.locked);
    expect(
      progress
          .tasksForStage('stage-1')
          .any((t) => t.status == JourneyTaskStatus.available),
      isTrue,
    );
  });

  test('a completed stage that gains a new unverified task reopens', () {
    // Why: new catalogue tasks gate stage completion, so members who finished
    // a stage before the task existed must see it active again.
    final defs = JourneyCatalog.tasksFor(pathway: null)
        .where((t) => t.stageId == 'stage-1')
        .toList();
    final newTask = defs.firstWhere((t) => t.id == 's1-data-protection');

    final progress = JourneyProgress(
      activeStageId: 'stage-1',
      entryStageId: 'stage-1',
      stageStatus: {'stage-1': JourneyStageUiStatus.completed},
      tasks: [
        for (final def in defs)
          JourneyTaskState(
            id: def.id,
            def: def,
            status: def.id == newTask.id
                ? JourneyTaskStatus.locked
                : JourneyTaskStatus.verified,
          ),
      ],
    );

    final mutated = repairJourneyStageStatuses(progress, isPlus: false);

    expect(mutated, isTrue);
    expect(progress.statusFor('stage-1'), JourneyStageUiStatus.active);
    expect(
      progress
          .tasksForStage('stage-1')
          .firstWhere((t) => t.id == newTask.id)
          .status,
      JourneyTaskStatus.available,
    );
    expect(
      progress
          .tasksForStage('stage-1')
          .where((t) => t.id != newTask.id)
          .every((t) => t.status == JourneyTaskStatus.verified),
      isTrue,
    );
  });

  test(
    'catalogue gap on a prior Completed stage reopens Active not Skipped',
    () {
      // Why: after Stage 3→4, new Stage 3 tasks must not flip the stage to
      // skippedUnverified (catch-up UI made every step look unfinished).
      final stage3Defs = JourneyCatalog.tasksFor(pathway: null)
          .where((t) => t.stageId == 'stage-3')
          .toList();
      final gap = stage3Defs.firstWhere((t) => t.id == 's3-housing-lease');
      final stage4Def = JourneyCatalog.tasksFor(pathway: null)
          .firstWhere((t) => t.stageId == 'stage-4');

      final progress = JourneyProgress(
        activeStageId: 'stage-4',
        entryStageId: 'stage-1',
        arrivedAt: DateTime.now(),
        stageStatus: {
          'stage-1': JourneyStageUiStatus.completed,
          'stage-2': JourneyStageUiStatus.completed,
          'stage-3': JourneyStageUiStatus.completed,
          'stage-4': JourneyStageUiStatus.active,
        },
        tasks: [
          for (final def in stage3Defs)
            JourneyTaskState(
              id: def.id,
              def: def,
              status: def.id == gap.id
                  ? JourneyTaskStatus.locked
                  : JourneyTaskStatus.verified,
            ),
          JourneyTaskState(
            id: stage4Def.id,
            def: stage4Def,
            status: JourneyTaskStatus.available,
          ),
        ],
      );

      final mutated = repairJourneyStageStatuses(progress, isPlus: true);

      expect(mutated, isTrue);
      expect(progress.statusFor('stage-3'), JourneyStageUiStatus.active);
      expect(
        progress.statusFor('stage-3'),
        isNot(JourneyStageUiStatus.skippedUnverified),
      );
      // Why: silent catalogue insert — leave the member on Stage 4; do not
      // reverse later stages or yank focus.
      expect(progress.activeStageId, 'stage-4');
      expect(progress.statusFor('stage-4'), JourneyStageUiStatus.active);
      expect(
        progress.tasksForStage('stage-3').firstWhere((t) => t.id == gap.id).status,
        JourneyTaskStatus.available,
      );
      expect(
        progress
            .tasksForStage('stage-3')
            .where((t) => t.id != gap.id)
            .every((t) => t.status == JourneyTaskStatus.verified),
        isTrue,
      );
      expect(progress.arrivedAt, isNotNull);
    },
  );

  test('keeps genuinely completed stages after arrival', () {
    final defs = JourneyCatalog.tasksFor(pathway: null)
        .where(
          (t) =>
              t.stageId == 'stage-1' ||
              t.stageId == 'stage-2' ||
              t.stageId == 'stage-3',
        )
        .toList();
    final stage4Def = JourneyCatalog.tasksFor(pathway: null)
        .firstWhere((t) => t.stageId == 'stage-4');

    final progress = JourneyProgress(
      activeStageId: 'stage-4',
      entryStageId: 'stage-1',
      arrivedAt: DateTime.now(),
      stageStatus: {
        'stage-1': JourneyStageUiStatus.completed,
        'stage-2': JourneyStageUiStatus.completed,
        'stage-3': JourneyStageUiStatus.completed,
        'stage-4': JourneyStageUiStatus.locked,
      },
      tasks: [
        for (final def in defs)
          JourneyTaskState(
            id: def.id,
            def: def,
            status: JourneyTaskStatus.verified,
          ),
        JourneyTaskState(
          id: stage4Def.id,
          def: stage4Def,
          status: JourneyTaskStatus.locked,
        ),
      ],
    );

    final mutated = repairJourneyStageStatuses(progress, isPlus: true);

    expect(mutated, isTrue); // unlocks stage-4
    expect(progress.arrivedAt, isNotNull);
    expect(progress.statusFor('stage-1'), JourneyStageUiStatus.completed);
    expect(progress.statusFor('stage-2'), JourneyStageUiStatus.completed);
    expect(progress.statusFor('stage-3'), JourneyStageUiStatus.completed);
    expect(progress.statusFor('stage-4'), JourneyStageUiStatus.active);
  });

  test('veteran skipped stages stay skipped after arrival', () {
    final stage4Def = JourneyCatalog.tasksFor(pathway: null)
        .firstWhere((t) => t.stageId == 'stage-4');
    final progress = JourneyProgress(
      activeStageId: 'stage-4',
      entryStageId: 'stage-4',
      arrivedAt: DateTime.now(),
      stageStatus: {
        'stage-1': JourneyStageUiStatus.skippedUnverified,
        'stage-2': JourneyStageUiStatus.skippedUnverified,
        'stage-3': JourneyStageUiStatus.skippedUnverified,
        'stage-4': JourneyStageUiStatus.locked,
      },
      tasks: [
        JourneyTaskState(
          id: stage4Def.id,
          def: stage4Def,
          status: JourneyTaskStatus.locked,
        ),
      ],
    );

    repairJourneyStageStatuses(progress, isPlus: true);

    expect(
      progress.statusFor('stage-1'),
      JourneyStageUiStatus.skippedUnverified,
    );
    expect(
      progress.statusFor('stage-2'),
      JourneyStageUiStatus.skippedUnverified,
    );
    expect(
      progress.statusFor('stage-3'),
      JourneyStageUiStatus.skippedUnverified,
    );
    expect(progress.statusFor('stage-4'), JourneyStageUiStatus.active);
  });

  test('heals sticky Active stages when every visible task is verified', () {
    // Why: after a catalogue demote, load can leave Stage 1–2 Active with only
    // checkmarks — members report In progress with no unchecked process.
    final stage1Defs = JourneyCatalog.tasksFor(pathway: null)
        .where((t) => t.stageId == 'stage-1')
        .toList();
    final stage2Defs = JourneyCatalog.tasksFor(pathway: null)
        .where((t) => t.stageId == 'stage-2')
        .take(2)
        .toList();
    final stage3Def = JourneyCatalog.tasksFor(pathway: null)
        .firstWhere((t) => t.stageId == 'stage-3');

    final progress = JourneyProgress(
      activeStageId: 'stage-3',
      entryStageId: 'stage-1',
      stageStatus: {
        'stage-1': JourneyStageUiStatus.active,
        'stage-2': JourneyStageUiStatus.active,
        'stage-3': JourneyStageUiStatus.active,
      },
      tasks: [
        for (final def in stage1Defs)
          JourneyTaskState(
            id: def.id,
            def: def,
            status: JourneyTaskStatus.verified,
          ),
        for (final def in stage2Defs)
          JourneyTaskState(
            id: def.id,
            def: def,
            status: JourneyTaskStatus.verified,
          ),
        JourneyTaskState(
          id: stage3Def.id,
          def: stage3Def,
          status: JourneyTaskStatus.available,
        ),
      ],
    );

    final mutated = repairJourneyStageStatuses(progress, isPlus: true);

    expect(mutated, isTrue);
    expect(progress.statusFor('stage-1'), JourneyStageUiStatus.completed);
    expect(progress.statusFor('stage-2'), JourneyStageUiStatus.completed);
    expect(progress.statusFor('stage-3'), JourneyStageUiStatus.active);
    expect(progress.activeStageId, 'stage-3');
  });

  test('heals Stage 1 skipped when entry is stage-1', () {
    final stage1Def = JourneyCatalog.tasksFor(pathway: null)
        .firstWhere((t) => t.stageId == 'stage-1');
    final progress = JourneyProgress(
      activeStageId: 'stage-2',
      entryStageId: 'stage-1',
      stageStatus: {
        'stage-1': JourneyStageUiStatus.skippedUnverified,
        'stage-2': JourneyStageUiStatus.active,
      },
      tasks: [
        JourneyTaskState(
          id: stage1Def.id,
          def: stage1Def,
          status: JourneyTaskStatus.locked,
        ),
      ],
    );

    final mutated = repairJourneyStageStatuses(progress, isPlus: true);

    expect(mutated, isTrue);
    expect(progress.statusFor('stage-1'), JourneyStageUiStatus.active);
    expect(progress.activeStageId, 'stage-1');
    expect(
      progress.tasksForStage('stage-1').first.status,
      JourneyTaskStatus.available,
    );
  });
}
