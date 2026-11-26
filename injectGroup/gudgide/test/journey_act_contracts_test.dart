import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/journey/journey_act_contracts.dart';

void main() {
  test('act contracts map TB and flights to milestones', () {
    expect(journeyActContractFor('s3-tb-test')?.milestoneKey, 'tb_test');
    expect(journeyActContractFor('s3-flights-book')?.milestoneKey, 'flight');
    expect(journeyActContractFor('s3-landing-cash'), isNull);
  });

  test('milestone satisfied only for booked or done', () {
    expect(journeyActMilestoneSatisfied('booked'), isTrue);
    expect(journeyActMilestoneSatisfied('done'), isTrue);
    expect(journeyActMilestoneSatisfied('provisional'), isFalse);
    expect(journeyActMilestoneSatisfied(null), isFalse);
  });
}
