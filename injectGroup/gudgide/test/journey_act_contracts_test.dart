import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/feature_flags.dart';
import 'package:gudgide/features/journey/journey_act_contracts.dart';

void main() {
  test('Stage 3 arrival handoff contracts', () {
    expect(
      journeyActContractFor('s3-visa-decision')?.milestoneKey,
      'visa_decision',
    );
    expect(
      journeyActContractFor('s3-purpose-prep')?.milestoneKey,
      'purpose_start',
    );
    expect(
      journeyActContractFor('s3-students-purpose-prep')?.milestoneKey,
      'purpose_start',
    );
    expect(
      journeyActContractFor('s3-workers-purpose-prep')?.milestoneKey,
      'purpose_start',
    );
    expect(
      journeyActContractFor('s3-family-purpose-prep')?.milestoneKey,
      'purpose_start',
    );
    expect(
      journeyActContractFor('s3-students-housing-search')?.milestoneKey,
      'housing_search',
    );
    expect(
      journeyActContractFor('s3-workers-housing-search')?.milestoneKey,
      'housing_search',
    );
    expect(
      journeyActContractFor('s3-housing-search')?.milestoneKey,
      'housing_search',
    );
    expect(
      journeyActContractFor('s3-scam-housing')?.milestoneKey,
      'scam_housing_search',
    );
    expect(
      journeyActContractFor('s3-scam-housing')?.proofMode,
      JourneyActProofMode.completion,
    );
    expect(
      journeyActContractFor('s3-housing-lease')?.milestoneKey,
      'housing_lease',
    );
    expect(
      journeyActContractFor('s3-housing-lease')?.proofMode,
      JourneyActProofMode.completion,
    );
    expect(
      journeyActContractFor('s3-fx-transfer')?.milestoneKey,
      'fx_transfer',
    );
    expect(
      journeyActContractFor('s3-housing-move-in')?.milestoneKey,
      'housing_move_in',
    );
    expect(
      journeyActContractFor('s3-travel-day')?.milestoneKey,
      'travel_day',
    );
    expect(
      journeyActContractFor('s3-airport-transit')?.proofMode,
      JourneyActProofMode.completion,
    );
    expect(
      journeyActContractFor('s3-confirm-arrived')?.milestoneKey,
      'arrived',
    );
  });

  test('Stage 3 appointment contracts map to logistics milestones', () {
    expect(journeyActContractFor('s3-tb-test')?.milestoneKey, 'tb_test');
    expect(journeyActContractFor('s3-flights-book')?.milestoneKey, 'flight');
    expect(
      journeyActContractFor('s3-asylum-interview')?.milestoneKey,
      'visa_interview',
    );
    expect(
      journeyActContractFor('s3-family-ihs')?.milestoneKey,
      'vac_biometrics',
    );
    expect(
      journeyActContractFor('s3-visitors-border')?.milestoneKey,
      'vac_biometrics',
    );
    final vac = journeyActContractFor('s3-ng-visa-appointment');
    expect(vac?.milestoneKey, 'vac_biometrics');
    expect(vac?.proofHint, contains('docs-ready'));
    expect(vac?.proofHint, contains('TB'));
    expect(vac?.command, contains('bring-pack'));
    expect(vac?.command, contains('preferred remind'));
    expect(vac?.command, contains('already booked'));
    final tb = journeyActContractFor('s3-tb-test');
    expect(tb?.command, contains('preferred remind'));
    expect(tb?.command, contains('already booked'));
    expect(journeyActContractFor('s3-landing-cash'), isNull);
    expect(journeyActContractFor('s3-students-cas'), isNull);
  });

  test('Stage 4–7 completion ACTs have hard gates', () {
    expect(journeyActContractFor('s4-housing')?.milestoneKey, 'move_in_pack');
    expect(
      journeyActContractFor('s4-housing')?.proofMode,
      JourneyActProofMode.completion,
    );
    expect(
      journeyActContractFor('s4-housing')?.command,
      contains('Reply here (paperclip)'),
    );
    expect(
      journeyActContractFor('s4-housing')?.command,
      contains('capture your move-in evidence now'),
    );
    expect(
      journeyActContractFor('s4-housing')?.command,
      contains('rather not upload'),
    );
    expect(
      journeyActContractFor('s4-housing')?.proofHint,
      contains('prefer chat-attached inventory'),
    );
    expect(
      journeyActContractFor('s4-scam-housing-job')?.milestoneKey,
      'scam_housing_job',
    );
    expect(
      journeyActContractFor('s4-students-campus-first')?.milestoneKey,
      'campus_settle',
    );
    expect(
      journeyActContractFor('s5-students-work-rules')?.milestoneKey,
      'student_work_rules',
    );
    expect(
      journeyActContractFor('s5-students-land-job-search')?.milestoneKey,
      'land_job_search',
    );
    expect(
      journeyActContractFor('s5-students-network-compete')?.milestoneKey,
      'network_compete',
    );
    expect(
      journeyActContractFor('s5-students-sponsor-ready')?.milestoneKey,
      'sponsor_ready',
    );
    expect(journeyActContractFor('s5-cv')?.milestoneKey, 'cv_localised');
    expect(journeyActContractFor('s6-ilr-tracker')?.milestoneKey, 'ilr_tracker');
    expect(journeyActContractFor('s7-wealth-plan')?.milestoneKey, 'wealth_plan');
  });

  test('Apple v1 risk flags stay off', () {
    expect(FeatureFlags.advisors, isFalse);
    expect(FeatureFlags.companyListings, isFalse);
    expect(FeatureFlags.organization, isFalse);
  });

  test('booked or done satisfies the act gate', () {
    expect(journeyActMilestoneSatisfied('booked'), isTrue);
    expect(journeyActMilestoneSatisfied('done'), isTrue);
    expect(journeyActMilestoneSatisfied('provisional'), isFalse);
    expect(journeyActMilestoneSatisfied(null), isFalse);
  });
}
