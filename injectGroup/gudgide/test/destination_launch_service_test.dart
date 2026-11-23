import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/services/destination_launch_service.dart';

void main() {
  test('cached launch check defaults to GB and NG live', () {
    final service = DestinationLaunchService();
    expect(service.isLaunched('GB'), isTrue);
    expect(service.isLaunched('gb'), isTrue);
    expect(service.isLaunched('NG'), isTrue);
    expect(service.isLaunched('ng'), isTrue);
    expect(service.isLaunched('CA'), isFalse);
    expect(service.isLaunched(''), isFalse);
  });

  test('soft-gate copy mentions notify', () {
    expect(
      DestinationLaunchCopy.softGateMessage.toLowerCase(),
      contains('notify'),
    );
    expect(
      DestinationLaunchCopy.softGateMessage.toLowerCase(),
      contains('account'),
    );
  });
}
