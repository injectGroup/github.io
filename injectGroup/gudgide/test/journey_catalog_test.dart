import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/features/journey/journey_catalog.dart';
import 'package:gudgide/features/journey/journey_models.dart';

void main() {
  test('britishCitizen pack spans stages 1–7 and hides visa dossiers', () {
    final tasks = JourneyCatalog.tasksFor(
      pathway: MigrationPathway.britishCitizen,
    );
    final ids = tasks.map((t) => t.id).toSet();
    final stages = tasks.map((t) => t.stageId).toSet();

    expect(stages, containsAll([
      'stage-1',
      'stage-2',
      'stage-3',
      'stage-4',
      'stage-5',
      'stage-6',
      'stage-7',
    ]));
    expect(ids, contains('s1-citizen-british-passport'));
    expect(ids, contains('s2-citizen-shipping'));
    expect(ids, contains('s3-citizen-learn-repatriation'));
    expect(ids, contains('s4-citizen-ni-id'));
    expect(ids, contains('s5-citizen-dual-tax'));
    expect(ids, contains('s6-citizen-sponsor-family'));
    expect(ids, contains('s7-citizen-wealth-plan'));

    expect(ids, isNot(contains('s3-learn-visa')));
    expect(ids, isNot(contains('s3-advisor-previsa')));
    expect(ids, isNot(contains('s3-workers-cos')));
    expect(ids, isNot(contains('s4-digital-status')));
  });

  test('workers still see visa briefing tasks', () {
    final ids = JourneyCatalog.tasksFor(pathway: MigrationPathway.workers)
        .map((t) => t.id)
        .toSet();
    expect(ids, contains('s3-learn-visa'));
    expect(ids, contains('s3-workers-cos'));
    expect(ids, isNot(contains('s1-citizen-british-passport')));
  });

  test('stage 1 overview has no stacked chat or profile CTA', () {
    final overview = JourneyCatalog.allTasks
        .firstWhere((t) => t.id == 's1-learn-overview');
    expect(overview.whyItMatters.toLowerCase(), contains('stage'));
    final body = overview.learnBody?.toLowerCase() ?? '';
    expect(body, contains('timeline'));
    expect(body, isNot(contains('speak to your guide')));
    expect(body, isNot(contains('already knows')));
    final workersAudit = JourneyCatalog.allTasks
        .firstWhere((t) => t.id == 's1-workers-credential-audit');
    final workersBody = workersAudit.learnBody?.toLowerCase() ?? '';
    expect(workersBody, contains('qualification'));
    expect(workersBody, isNot(contains('speak to your guide')));
  });

  test('stage 1 overview and credential audit collectFields do not overlap', () {
    final overview = JourneyCatalog.allTasks
        .firstWhere((t) => t.id == 's1-learn-overview');
    final workersAudit = JourneyCatalog.allTasks
        .firstWhere((t) => t.id == 's1-workers-credential-audit');
    expect(overview.collectFields, containsAll(['timelineNote', 'openToOtherDestinations']));
    expect(overview.collectFields, isNot(contains('salaryAmount')));
    expect(overview.collectFields, isNot(contains('highestQualification')));
    expect(workersAudit.collectFields, contains('highestQualification'));
    expect(workersAudit.collectFields, contains('salaryAmount'));
    expect(
      overview.collectFields.toSet().intersection(workersAudit.collectFields.toSet()),
      isEmpty,
    );
    for (final key in [...overview.collectFields, ...workersAudit.collectFields]) {
      expect(kRelocationProfileKeys.contains(key), isTrue, reason: key);
    }
  });
}
