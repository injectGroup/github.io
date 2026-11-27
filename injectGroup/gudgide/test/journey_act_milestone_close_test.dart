import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/journey/journey_act_contracts.dart';
import 'package:gudgide/features/journey/journey_catalog.dart';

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

  test('flights learnBody does not re-ask booking TB after the TB step', () {
    final flights = JourneyCatalog.allTasks.firstWhere(
      (t) => t.id == 's3-flights-book',
    );
    final body = flights.learnBody!.toLowerCase();
    expect(body, contains('do not re-ask to book a tb test'));
    expect(body, isNot(contains('timing vs visa/tb')));
  });
}
