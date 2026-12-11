import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/feedback_category.dart';
import 'package:gudgide/features/journey/journey_end_feedback_draft.dart';

void main() {
  group('parseJourneyEndFeedbackDraft', () {
    test('returns plain chat when markers are missing', () {
      const reply = 'Tell me a bit more about what felt confusing.';
      final parsed = parseJourneyEndFeedbackDraft(reply);
      expect(parsed.chatText, reply);
      expect(parsed.draft, isNull);
      expect(parsed.category, isNull);
    });

    test('extracts draft and category markers', () {
      const reply = '''
Here is a draft you can edit before sending.

FEEDBACK_DRAFT:
I finished Stage 7 and the companion made the wealth steps clearer. One sticky keyboard on iPhone login was frustrating.
FEEDBACK_CATEGORY: praise
''';
      final parsed = parseJourneyEndFeedbackDraft(reply);
      expect(parsed.chatText, contains('Here is a draft'));
      expect(parsed.draft, contains('I finished Stage 7'));
      expect(parsed.draft, contains('sticky keyboard'));
      expect(parsed.category, FeedbackCategory.praise);
    });

    test('accepts draft without category', () {
      const reply = '''
Ready when you are.

FEEDBACK_DRAFT:
Please add a calendar reminder tip earlier in Stage 3.
''';
      final parsed = parseJourneyEndFeedbackDraft(reply);
      expect(parsed.draft, contains('calendar reminder'));
      expect(parsed.category, isNull);
      expect(parsed.chatText, contains('Ready when you are'));
    });

    test('strips fenced draft bodies', () {
      const reply = '''
Draft ready.

FEEDBACK_DRAFT:
```text
I loved the badges of honour at the end.
```
FEEDBACK_CATEGORY: general
''';
      final parsed = parseJourneyEndFeedbackDraft(reply);
      expect(parsed.draft, 'I loved the badges of honour at the end.');
      expect(parsed.category, FeedbackCategory.general);
    });
  });

  test('wrapJourneyEndFeedbackAsk includes coach preamble and member line', () {
    final wrapped = wrapJourneyEndFeedbackAsk('It felt supportive.');
    expect(wrapped, contains(kJourneyEndFeedbackCoachPreamble));
    expect(wrapped, contains('Member message:'));
    expect(wrapped, contains('It felt supportive.'));
  });
}
