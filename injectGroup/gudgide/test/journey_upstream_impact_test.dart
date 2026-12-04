import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/features/journey/journey_catalog.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/features/journey/journey_upstream_impact.dart';

JourneyProgress _workersProgress(List<String> verifiedIds) {
  final defs = JourneyCatalog.tasksFor(pathway: MigrationPathway.workers);
  final tasks = [
    for (final d in defs)
      JourneyTaskState(
        id: d.id,
        def: d,
        status: verifiedIds.contains(d.id)
            ? JourneyTaskStatus.verified
            : JourneyTaskStatus.available,
      ),
  ];
  return JourneyProgress(
    pathway: MigrationPathway.workers,
    corridor: Corridor.nigeria,
    tasks: tasks,
    stageStatus: {
      for (final s in JourneyCatalog.stages)
        s.id: JourneyStageUiStatus.active,
    },
  );
}

void main() {
  test('submissionMeaningfullyChanged ignores whitespace-only diffs', () {
    expect(
      submissionMeaningfullyChanged('Hello world', '  hello   world '),
      isFalse,
    );
    expect(
      submissionMeaningfullyChanged('Hello', 'Hello there'),
      isTrue,
    );
  });

  test('visa decision edge demotes later verified housing and flights', () {
    final progress = _workersProgress(const [
      's3-visa-decision',
      's3-workers-housing-search',
      's3-flights-book',
      's3-travel-day',
    ]);

    final plan = planUpstreamImpact(
      sourceTaskId: 's3-visa-decision',
      progress: progress,
      forceSourceFields: true,
    );

    expect(plan.affectedTaskIds, contains('s3-workers-housing-search'));
    expect(plan.affectedTaskIds, contains('s3-flights-book'));
    expect(plan.affectedTaskIds, contains('s3-travel-day'));
    expect(plan.affectedTaskIds, isNot(contains('s3-visa-decision')));
    expect(plan.memberSummary.toLowerCase(), contains('revisit'));
    expect(plan.companionAdvisory, contains('s3-flights-book'));
  });

  test('field overlap catches later funding-related verified steps', () {
    // Track-scoped funding step may be absent from pathway filter — seed it.
    final progress = _workersProgress(const [
      's3-fx-transfer',
      's3-landing-cash',
    ]);
    final fundingDef = JourneyCatalog.allTasks
        .firstWhere((d) => d.id == 's2-funding-self');
    progress.tasks.insert(
      0,
      JourneyTaskState(
        id: fundingDef.id,
        def: fundingDef,
        status: JourneyTaskStatus.verified,
      ),
    );

    final plan = planUpstreamImpact(
      sourceTaskId: 's2-funding-self',
      progress: progress,
      changedFields: const {'fundingSource'},
    );

    expect(plan.affectedTaskIds, contains('s3-fx-transfer'));
    expect(plan.affectedTaskIds, contains('s3-landing-cash'));
  });

  test('no cascade when later tasks are not verified', () {
    final progress = _workersProgress(const ['s3-visa-decision']);
    final plan = planUpstreamImpact(
      sourceTaskId: 's3-visa-decision',
      progress: progress,
      forceSourceFields: true,
    );
    expect(plan.isEmpty, isTrue);
  });

  test('applyUpstreamImpactPlan marks needsRevision and stores advisory', () {
    final progress = _workersProgress(const [
      's3-visa-decision',
      's3-flights-book',
    ]);
    progress.stageStatus['stage-3'] = JourneyStageUiStatus.completed;

    final plan = planUpstreamImpact(
      sourceTaskId: 's3-visa-decision',
      progress: progress,
      forceSourceFields: true,
    );
    applyUpstreamImpactPlan(progress, plan);

    final flights = progress.tasks.firstWhere((t) => t.id == 's3-flights-book');
    expect(flights.status, JourneyTaskStatus.needsRevision);
    expect(progress.stageStatus['stage-3'], JourneyStageUiStatus.active);
    expect(progress.lastImpactTaskIds, contains('s3-flights-book'));
    expect(progress.lastImpactAdvisory, isNotEmpty);
  });

  test('unchanged submit path: plan with empty fields and no edges is empty', () {
    final progress = _workersProgress(const [
      's4-healthcare',
      's4-financial-rails',
    ]);
    final plan = planUpstreamImpact(
      sourceTaskId: 's4-healthcare',
      progress: progress,
    );
    expect(plan.isEmpty, isTrue);
  });
}
