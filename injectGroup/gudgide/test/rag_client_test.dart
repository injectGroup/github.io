import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/services/companion_router.dart';
import 'package:gudgide/services/rag_client.dart';

void main() {
  test('CompanionRouter agency hint for booking language', () {
    expect(
      CompanionRouter.forMessage(
        'I need to book a flight and biometrics appointment',
      ),
      GuideCompanion.agency,
    );
  });

  test('ask onboarding without Firebase falls back offline with extract', () async {
    final client = RagClient();
    final reply = await client.ask(
      'Ada Okafor',
      context: const RagAskContext(surface: 'onboarding', stage: 'firstName'),
    );
    expect(reply.offline, isTrue);
    expect(reply.extract?['firstName'], 'Ada');
    expect(reply.extract?['lastName'], 'Okafor');
    expect(reply.companion, GuideCompanion.general);
  });

  test('ask community without Firebase uses agency offline stub for bookings', () async {
    final client = RagClient();
    final reply = await client.ask(
      'Please book a flight for me',
      context: const RagAskContext(surface: 'community'),
    );
    expect(reply.offline, isTrue);
    expect(reply.companion, GuideCompanion.agency);
    expect(reply.citations, isNotEmpty);
  });
}
