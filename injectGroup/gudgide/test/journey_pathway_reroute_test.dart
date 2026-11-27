import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/features/journey/journey_pathway_reroute.dart';

void main() {
  test('Student → Worker carries shared logistics and retires CAS', () {
    final plan = planPathwayReroute(
      from: MigrationPathway.students,
      to: MigrationPathway.workers,
      priorTaskIds: const [
        's1-learn-overview',
        's1-students-roi',
        's3-students-cas',
        's3-students-purpose-prep',
        's3-documents-vault',
        's3-flights-book',
      ],
      priorMilestoneKeys: const {
        'purpose_start',
        'housing_search',
        'flight',
        'tb_test',
      },
    );

    expect(plan.carryTaskIds, contains('s1-learn-overview'));
    expect(plan.carryTaskIds, contains('s3-documents-vault'));
    expect(plan.carryTaskIds, contains('s3-flights-book'));
    expect(plan.retireTaskIds, contains('s1-students-roi'));
    expect(plan.retireTaskIds, contains('s3-students-cas'));
    expect(plan.retireTaskIds, contains('s3-students-purpose-prep'));
    expect(plan.freshTaskIds, contains('s3-workers-cos'));
    expect(plan.freshTaskIds, contains('s3-workers-purpose-prep'));
    expect(plan.survivingMilestoneKeys, containsAll(['flight', 'tb_test']));
    expect(plan.dropMilestoneKeys, containsAll(['purpose_start', 'housing_search']));
    expect(plan.memberSummary.toLowerCase(), contains('worker'));
  });

  test('same pathway reseed keeps prior ids that still match', () {
    final plan = planPathwayReroute(
      from: MigrationPathway.workers,
      to: MigrationPathway.workers,
      priorTaskIds: const ['s1-learn-overview', 's3-workers-cos'],
    );
    expect(plan.retireTaskIds, isEmpty);
    expect(plan.carryTaskIds, containsAll(['s1-learn-overview', 's3-workers-cos']));
  });

  test('GB→NG destination flip retires UKVI FX spine and adds NG pack', () {
    final plan = planPathwayReroute(
      from: MigrationPathway.students,
      to: MigrationPathway.students,
      priorTaskIds: const [
        's1-learn-overview',
        's3-fx-transfer',
        's3-students-cas',
        's3-confirm-arrived',
      ],
      destinationCountry: 'NG',
    );
    expect(plan.retireTaskIds, contains('s1-learn-overview'));
    expect(plan.retireTaskIds, contains('s3-fx-transfer'));
    expect(plan.retireTaskIds, contains('s3-students-cas'));
    expect(plan.retireTaskIds, contains('s3-confirm-arrived'));
    expect(plan.freshTaskIds, contains('s1-ng-dest-overview'));
    expect(plan.freshTaskIds, contains('s3-ng-dest-confirm-arrived'));
    expect(plan.freshTaskIds, isNot(contains('s3-fx-transfer')));
    expect(destinationCountryChanged('GB', 'NG'), isTrue);
    expect(destinationCountryChanged(null, 'GB'), isFalse);
    final summary = destinationRerouteMemberSummary(
      fromDestination: 'GB',
      toDestination: 'NG',
      plan: plan,
    );
    expect(summary.toLowerCase(), contains('nigeria'));
  });
}
