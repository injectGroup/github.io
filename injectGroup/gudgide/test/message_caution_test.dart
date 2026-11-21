import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/chat/message_caution_sheet.dart';
import 'package:gudgide/services/moderation.dart';

void main() {
  group('ModerationService.assessSendCaution', () {
    test('flags contact before soft patterns', () {
      final caution = ModerationService.assessSendCaution(
        'whatsapp me about my passport number',
      );
      expect(caution?.kind, MessageCautionKind.contact);
      expect(caution?.blocksAfterAcknowledge, isTrue);
      expect(caution?.marksRedBubble, isFalse);
    });

    test('flags soft PII for red-bubble send', () {
      final caution = ModerationService.assessSendCaution(
        'Send your passport number so I can check',
      );
      expect(caution?.kind, MessageCautionKind.softPii);
      expect(caution?.marksRedBubble, isTrue);
      expect(caution?.blocksAfterAcknowledge, isFalse);
    });

    test('flags solicitation for red-bubble send', () {
      final caution = ModerationService.assessSendCaution(
        'Please send me money via western union',
      );
      expect(caution?.kind, MessageCautionKind.solicitation);
      expect(caution?.marksRedBubble, isTrue);
    });

    test('flags mentorship offers', () {
      final caution = ModerationService.assessSendCaution(
        'I can mentor you on visas for a fee',
      );
      expect(caution?.kind, MessageCautionKind.mentorship);
      expect(caution?.blocksAfterAcknowledge, isTrue);
    });

    test('safe drafts skip the gate', () {
      expect(
        ModerationService.assessSendCaution('How long is the Student Visa?'),
        isNull,
      );
    });
  });

  testWidgets('MessageCautionSheet Edit keeps outcome edit', (tester) async {
    MessageCautionOutcome? outcome;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                outcome = await MessageCautionSheet.open(
                  context,
                  caution: MessageCaution.softPii,
                  draft: 'Share your bank details',
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Message warning'), findsOneWidget);
    expect(find.textContaining('Personal details'), findsWidgets);
    await tester.tap(find.text('Edit message'));
    await tester.pumpAndSettle();
    expect(outcome, MessageCautionOutcome.edit);
  });

  testWidgets('MessageCautionSheet Send anyway returns sendAnyway', (
    tester,
  ) async {
    MessageCautionOutcome? outcome;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                outcome = await MessageCautionSheet.open(
                  context,
                  caution: MessageCaution.solicitation,
                  draft: 'Please send me money',
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send anyway'));
    await tester.pumpAndSettle();
    expect(outcome, MessageCautionOutcome.sendAnyway);
  });
}
