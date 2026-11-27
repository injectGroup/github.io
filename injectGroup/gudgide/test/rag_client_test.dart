import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/ai_consent.dart';
import 'package:gudgide/services/ai_consent_store.dart';
import 'package:gudgide/services/companion_router.dart';
import 'package:gudgide/services/rag_client.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  // Why: the offline and outage tests below check what happens after consent,
  // so the member starts with consent granted. The consent gate has its own
  // group further down.
  setUp(() {
    final granted = AiConsentRecord(
      granted: true,
      version: aiConsentVersion,
      decidedAt: DateTime.utc(2026, 11, 19),
      synced: true,
    );
    SharedPreferences.setMockInitialValues({
      'ai_consent_record_v1': jsonEncode(granted.toJson()),
    });
  });

  group('AI consent gate', () {
    test('the first question gets the fixed prompt and no model answer', () async {
      SharedPreferences.setMockInitialValues({});
      final reply = await RagClient().ask(
        'Can I get a visa to work in London?',
        context: const RagAskContext(surface: 'community'),
      );
      expect(reply.text, AiConsentCopy.prompt);
      expect(reply.offline, isFalse);
    });

    test('agreeing answers the question that was held back', () async {
      SharedPreferences.setMockInitialValues({});
      final client = RagClient();
      await client.ask(
        'Can I get a visa to work in London?',
        context: const RagAskContext(surface: 'community'),
      );

      // Firebase is not running in tests, so the held question reaches the
      // offline fallback. What matters is that it was answered, not prompted again.
      final reply = await client.ask(
        'I agree',
        context: const RagAskContext(surface: 'community'),
      );
      expect(reply.text, isNot(AiConsentCopy.prompt));
      expect(reply.offline, isTrue);
      expect(await client.aiConsentGranted(), isTrue);
    });

    test('refusing keeps the guide silent and sends nothing to the model',
        () async {
      SharedPreferences.setMockInitialValues({});
      final client = RagClient();
      await client.ask(
        'Can I get a visa?',
        context: const RagAskContext(surface: 'community'),
      );
      final refusal = await client.ask(
        "I don't agree",
        context: const RagAskContext(surface: 'community'),
      );
      expect(refusal.text, AiConsentCopy.declined);

      final later = await client.ask(
        'Can I still ask a question?',
        context: const RagAskContext(surface: 'community'),
      );
      expect(later.text, AiConsentCopy.declined);
      expect(later.offline, isFalse);
      expect(await client.aiConsentGranted(), isFalse);
    });
  });

  test('CompanionRouter agency hint for booking language', () {
    expect(
      CompanionRouter.forMessage(
        'I need to book a flight and biometrics appointment',
      ),
      GuideCompanion.agency,
    );
  });

  group('onboarding never fakes the guide', () {
    // Why: tests have no Firebase, so every callable throws — the same path as
    // a production outage. The old fallback treated "I made a mistake…" as a
    // question and replied with a canned account speech.
    for (final message in [
      'can i not access the app without sharing personal information?',
      'I made a mistake on my first name, it is “Abdulkadir”',
      'Ada',
      'Ada Okafor',
    ]) {
      test('conversation turn throws RagUnavailableException: $message', () {
        final client = RagClient();
        expect(
          client.ask(
            message,
            context: const RagAskContext(surface: 'onboarding', stage: 'lastName'),
          ),
          throwsA(isA<RagUnavailableException>()),
        );
      });
    }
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

  test('offline wrong_password accepts a switch email', () async {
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

  test('community outage leads with send-again recovery copy', () async {
    final reply = await RagClient().ask(
      'What is the NHS surcharge?',
      context: const RagAskContext(surface: 'community'),
    );
    expect(reply.offline, isTrue);
    expect(reply.text, startsWith(kGuideOfflineRecoveryCopy));
  });
}
