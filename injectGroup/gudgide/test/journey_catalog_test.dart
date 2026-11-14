import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/features/journey/journey_catalog.dart';
import 'package:gudgide/features/journey/journey_models.dart';

void main() {
  test('catalog has seven stages; 6–7 are education-only', () {
    expect(JourneyCatalog.stages.length, 7);
    expect(JourneyCatalog.stageById('stage-6').educationOnly, isTrue);
    expect(JourneyCatalog.stageById('stage-7').educationOnly, isTrue);
    expect(JourneyCatalog.stageById('stage-6').comingSoon, isFalse);
    expect(
      JourneyCatalog.tasksFor(pathway: MigrationPathway.workers)
          .any((t) => t.stageId == 'stage-6'),
      isTrue,
    );
  });

  test('every learn task has a learnBody', () {
    for (final t in JourneyCatalog.allTasks) {
      if (t.kind == JourneyTaskKind.learn) {
        expect(t.learnBody, isNotNull, reason: t.id);
        expect(t.learnBody!.trim(), isNotEmpty, reason: t.id);
      }
      expect(t.whyItMatters.trim(), isNotEmpty, reason: t.id);
    }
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
