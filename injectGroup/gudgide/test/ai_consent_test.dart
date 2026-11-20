import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/ai_consent.dart';
import 'package:gudgide/services/ai_consent_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('classifyAiConsentReply', () {
    test('reads clear agreement, with or without punctuation and case', () {
      for (final text in [
        'I agree',
        'i agree.',
        '  YES ',
        'ok',
        'Okay!',
        'I consent',
        'I accept',
      ]) {
        expect(classifyAiConsentReply(text), AiConsentReply.agree, reason: text);
      }
    });

    test('reads refusal, including the apostrophe-free spelling', () {
      for (final text in [
        "I don't agree",
        'I dont agree',
        'I do not agree',
        'No',
        'no thanks',
        'I disagree',
        'I decline',
      ]) {
        expect(classifyAiConsentReply(text), AiConsentReply.decline, reason: text);
      }
    });

    test('treats a real question or empty text as unclear, not consent', () {
      expect(
        classifyAiConsentReply('What visa do I need to work in London?'),
        AiConsentReply.unclear,
      );
      expect(classifyAiConsentReply('   '), AiConsentReply.unclear);
      expect(classifyAiConsentReply('maybe later'), AiConsentReply.unclear);
    });

    test('does not read "know" as "no"', () {
      expect(classifyAiConsentReply('know'), AiConsentReply.unclear);
    });
  });

  group('nextAiConsentAction', () {
    AiConsentAction step(
      AiConsentStatus status, {
      bool pending = false,
      AiConsentReply reply = AiConsentReply.unclear,
    }) =>
        nextAiConsentAction(
          status: status,
          hasPendingQuestion: pending,
          reply: reply,
        );

    test('granted members always reach the AI', () {
      expect(step(AiConsentStatus.granted), AiConsentAction.answer);
      expect(
        step(AiConsentStatus.granted, reply: AiConsentReply.decline),
        AiConsentAction.answer,
      );
    });

    test('declined members stay silent, and only "I agree" re-enables', () {
      expect(
        step(AiConsentStatus.declined, reply: AiConsentReply.agree),
        AiConsentAction.acceptOnly,
      );
      expect(
        step(AiConsentStatus.declined, reply: AiConsentReply.unclear),
        AiConsentAction.declinedSilence,
      );
      expect(
        step(AiConsentStatus.declined, reply: AiConsentReply.decline),
        AiConsentAction.declinedSilence,
      );
    });

    test('a "yes" before the prompt was shown does not count as consent', () {
      expect(
        step(AiConsentStatus.unknown, reply: AiConsentReply.agree),
        AiConsentAction.promptMember,
      );
    });

    test('the prompt is shown first to a member with no decision', () {
      expect(step(AiConsentStatus.unknown), AiConsentAction.promptMember);
    });

    test('an answer to the prompt is applied to the waiting question', () {
      expect(
        step(
          AiConsentStatus.unknown,
          pending: true,
          reply: AiConsentReply.agree,
        ),
        AiConsentAction.acceptAndAnswerPending,
      );
      expect(
        step(
          AiConsentStatus.unknown,
          pending: true,
          reply: AiConsentReply.decline,
        ),
        AiConsentAction.declineAck,
      );
      expect(
        step(AiConsentStatus.unknown, pending: true),
        AiConsentAction.unclearAskAgain,
      );
    });
  });

  group('AiConsentStore', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('round-trips a decision for the current version', () async {
      final store = AiConsentStore();
      final decidedAt = DateTime.utc(2026, 11, 19, 9, 30);
      await store.save(
        AiConsentRecord(
          granted: true,
          version: aiConsentVersion,
          decidedAt: decidedAt,
        ),
      );

      final loaded = await store.load();
      expect(loaded, isNotNull);
      expect(loaded!.granted, isTrue);
      expect(loaded.status, AiConsentStatus.granted);
      expect(loaded.decidedAt, decidedAt);
      expect(loaded.synced, isFalse);
    });

    test('ignores a decision made for an older notice version', () async {
      SharedPreferences.setMockInitialValues({
        'ai_consent_record_v1':
            '{"granted":true,"version":"2020-01-01","decidedAt":"2020-01-01T00:00:00Z","synced":true}',
      });
      expect(await AiConsentStore().load(), isNull);
    });

    test('treats corrupt storage as no decision, so the member is asked again',
        () async {
      SharedPreferences.setMockInitialValues({
        'ai_consent_record_v1': 'not json',
      });
      expect(await AiConsentStore().load(), isNull);
    });

    test('clear removes the decision', () async {
      final store = AiConsentStore();
      await store.save(
        AiConsentRecord(
          granted: false,
          version: aiConsentVersion,
          decidedAt: DateTime.utc(2026, 11, 19),
        ),
      );
      await store.clear();
      expect(await store.load(), isNull);
    });

    group('when device storage is unavailable', () {
      Future<SharedPreferences> unavailable() =>
          Future<SharedPreferences>.error(
            PlatformException(code: 'channel-error'),
          );

      final decision = AiConsentRecord(
        granted: true,
        version: aiConsentVersion,
        decidedAt: DateTime.utc(2026, 11, 19),
      );

      // Why: the session fallback is process-wide, so clear it between tests.
      tearDown(() => AiConsentStore(preferencesLoader: unavailable).clear());

      test('load returns no decision instead of throwing', () async {
        final store = AiConsentStore(preferencesLoader: unavailable);
        expect(await store.load(), isNull);
      });

      test('save and clear do not throw', () async {
        final store = AiConsentStore(preferencesLoader: unavailable);
        await store.save(decision);
        await store.clear();
      });

      test('a decision made this session still applies until cleared', () async {
        final store = AiConsentStore(preferencesLoader: unavailable);
        await store.save(decision);
        expect((await store.load())?.granted, isTrue);

        await store.clear();
        expect(await store.load(), isNull);
      });

      test('a decision made in Settings is still on when Settings reopens',
          () async {
        await AiConsentStore(preferencesLoader: unavailable).save(decision);

        // A new store object, as created when Settings is opened again.
        final reopened = AiConsentStore(preferencesLoader: unavailable);
        expect((await reopened.load())?.granted, isTrue);
      });
    });
  });
}
