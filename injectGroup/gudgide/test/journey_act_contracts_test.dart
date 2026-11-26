import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/feature_flags.dart';
import 'package:gudgide/features/journey/journey_act_contracts.dart';

void main() {
  test('act contracts map booking steps to milestones', () {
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
    expect(journeyActContractFor('s3-landing-cash'), isNull);
    expect(journeyActContractFor('s3-students-cas'), isNull);
  });

  test('Apple v1 feature flags stay off', () {
    // Why: Journey expansion must not flip App Store deferred surfaces.
    expect(FeatureFlags.advisors, isFalse);
    expect(FeatureFlags.companyListings, isFalse);
    expect(FeatureFlags.organization, isFalse);
  });

  test('milestone satisfied only for booked or done', () {
    expect(journeyActMilestoneSatisfied('booked'), isTrue);
    expect(journeyActMilestoneSatisfied('done'), isTrue);
    expect(journeyActMilestoneSatisfied('provisional'), isFalse);
    expect(journeyActMilestoneSatisfied(null), isFalse);
  });
}
