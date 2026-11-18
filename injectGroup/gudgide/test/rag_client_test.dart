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

  test('offline onboarding does not treat a privacy question as a name', () async {
    final client = RagClient();
    final reply = await client.ask(
      'can i not access the app without sharing personal information?',
      context: const RagAskContext(surface: 'onboarding', stage: 'firstName'),
    );
    expect(reply.offline, isTrue);
    expect(reply.stageComplete, isFalse);
    expect(reply.extract, isNull);
    expect(reply.text.toLowerCase(), isNot(contains('nice to meet you, can')));
    expect(reply.companion, GuideCompanion.general);
  });

  test('offline onboarding accepts a clear first name', () async {
    final client = RagClient();
    final reply = await client.ask(
      'Ada',
      context: const RagAskContext(surface: 'onboarding', stage: 'firstName'),
    );
    expect(reply.stageComplete, isTrue);
    expect(reply.extract?['firstName'], 'Ada');
  });

  test('offline onboarding splits a clear full name', () async {
    final client = RagClient();
    final reply = await client.ask(
      'Ada Okafor',
      context: const RagAskContext(surface: 'onboarding', stage: 'firstName'),
    );
    expect(reply.stageComplete, isTrue);
    expect(reply.extract?['firstName'], 'Ada');
    expect(reply.extract?['lastName'], 'Okafor');
    expect(reply.text, contains('email'));
    expect(reply.text, isNot(contains('last name')));
  });

  test('offline authEvent signed_in narrates welcome back', () async {
    final client = RagClient();
    final reply = await client.ask(
      'Password submitted for account setup.',
      context: const RagAskContext(
        surface: 'onboarding',
        stage: 'accountAuth',
        authEvent: {
          'outcome': 'signed_in',
          'email': 'ada@example.com',
          'emailVerified': 'true',
        },
      ),
    );
    expect(reply.offline, isTrue);
    expect(reply.stageComplete, isTrue);
    expect(reply.extract?['intent'], 'continue');
    expect(reply.text.toLowerCase(), contains('signed in'));
  });

  test('offline existingAccount accepts a switch email', () async {
    final client = RagClient();
    final reply = await client.ask(
      'newada@example.com',
      context: const RagAskContext(
        surface: 'onboarding',
        stage: 'existingAccount',
        authEvent: {
          'outcome': 'wrong_password',
          'email': 'ada@example.com',
        },
      ),
    );
    expect(reply.stageComplete, isTrue);
    expect(reply.extract?['intent'], 'switchEmail');
    expect(reply.extract?['email'], 'newada@example.com');
  });

  test('offline otp_failed asks to retry confirmation number', () async {
    final client = RagClient();
    final reply = await client.ask(
      'The confirmation code did not match.',
      context: const RagAskContext(
        surface: 'onboarding',
        stage: 'awaitOtp',
        authEvent: {
          'outcome': 'otp_failed',
          'email': 'ada@example.com',
        },
      ),
    );
    expect(reply.offline, isTrue);
    expect(reply.stageComplete, isFalse);
    expect(reply.extract?['intent'], 'awaitOtp');
    expect(reply.text.toLowerCase(), contains('did not match'));
    expect(
      reply.text.toLowerCase(),
      isNot(contains('tell me how i can help')),
    );
  });

  test('offline otp_verified confirms match and continues', () async {
    final client = RagClient();
    final reply = await client.ask(
      'Email confirmation succeeded.',
      context: const RagAskContext(
        surface: 'onboarding',
        stage: 'accountAuth',
        authEvent: {
          'outcome': 'otp_verified',
          'email': 'ada@example.com',
        },
      ),
    );
    expect(reply.stageComplete, isTrue);
    expect(reply.extract?['intent'], 'continue');
    expect(reply.text.toLowerCase(), contains('confirmed'));
    expect(
      reply.text.toLowerCase(),
      isNot(contains('tell me how i can help')),
    );
  });

  test('wantsCommunityGuideReply for questions and @gudgide', () {
    expect(RagClient.wantsCommunityGuideReply('What is the NHS surcharge?'), isTrue);
    expect(RagClient.wantsCommunityGuideReply('@gudgide remind me about CAS'), isTrue);
    expect(RagClient.wantsCommunityGuideReply('@AI help with housing'), isTrue);
    expect(
      RagClient.wantsCommunityGuideReply('Welcome everyone to the room'),
      isFalse,
    );
  });
}
