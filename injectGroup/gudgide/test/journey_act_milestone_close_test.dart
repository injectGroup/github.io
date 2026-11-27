import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/journey/journey_act_contracts.dart';

void main() {
  test('TB and Nigeria visa biometrics steps own logistics milestones', () {
    expect(journeyActContractFor('s3-tb-test')?.milestoneKey, 'tb_test');
    expect(
      journeyActContractFor('s3-ng-visa-appointment')?.milestoneKey,
      'vac_biometrics',
    );
  });

  test('booked and done satisfy the act gate used after verify close', () {
    expect(journeyActMilestoneSatisfied('booked'), isTrue);
    expect(journeyActMilestoneSatisfied('done'), isTrue);
    expect(journeyActMilestoneSatisfied('provisional'), isFalse);
    expect(journeyActMilestoneSatisfied(null), isFalse);
  });
}
