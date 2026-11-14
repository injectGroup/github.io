import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/features/journey/journey_catalog.dart';
import 'package:gudgide/features/journey/journey_models.dart';

void main() {
  test('catalog has seven stages and coming-soon on 6–7', () {
    expect(JourneyCatalog.stages.length, 7);
    expect(JourneyCatalog.stageById('stage-6').comingSoon, isTrue);
    expect(JourneyCatalog.stageById('stage-7').comingSoon, isTrue);
  });

  test('workers pathway gets worker-specific stage 1 tasks', () {
    final tasks = JourneyCatalog.tasksFor(pathway: MigrationPathway.workers);
    expect(tasks.any((t) => t.id == 's1-workers-credential-audit'), isTrue);
    expect(tasks.any((t) => t.id == 's1-students-roi'), isFalse);
  });

  test('funding track filters capital vs self-funded tasks', () {
    final self = JourneyCatalog.tasksFor(
      pathway: MigrationPathway.workers,
      selectedTracks: const {'funding_track': 'self_funded'},
    );
    expect(self.any((t) => t.id == 's2-funding-self'), isTrue);
    expect(self.any((t) => t.id == 's2-funding-capital'), isFalse);

    final capital = JourneyCatalog.tasksFor(
      pathway: MigrationPathway.workers,
      selectedTracks: const {'funding_track': 'capital_sponsorship'},
    );
    expect(capital.any((t) => t.id == 's2-funding-capital'), isTrue);
  });

  test('advisor checkpoint exists in stage 3', () {
    final tasks = JourneyCatalog.tasksFor(pathway: MigrationPathway.students);
    expect(
      tasks.any(
        (t) =>
            t.stageId == 'stage-3' &&
            t.kind == JourneyTaskKind.advisorCheckpoint,
      ),
      isTrue,
    );
  });

  test('parseStageStatus understands skipped_unverified', () {
    expect(
      parseStageStatus('skipped_unverified'),
      JourneyStageUiStatus.skippedUnverified,
    );
  });
}
