import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/journey/journey_catalog.dart';
import 'package:gudgide/features/journey/journey_form_reveal.dart';
import 'package:gudgide/features/journey/journey_models.dart';

void main() {
  test('Suggested draft block is salvaged from chat text', () {
    const text = 'Here you go.\n\n—\nSuggested draft:\nLine one\nLine two';
    expect(companionSuggestedDraftFromText(text), 'Line one\nLine two');
    expect(companionSuggestedDraftFromText('No block here'), isNull);
  });

  test('CAS prose claim salvages into draft body', () {
    const text = '''
For your CAS shield, precision is everything. Verify every character matches your passport and that tuition reflects any scholarship.

When it comes to credibility interview prep, speak naturally about why this course fits your career and how your funds cover maintenance.

According to Student visa rules, interviewers assess genuine intention. I have prepared your complete CAS and credibility prep draft directly in the step sheet so you can review and save it.

This is information about published rules, not personalised immigration advice.
''';
    expect(companionTextClaimsFormDraftReady(text), isTrue);
    final body = companionSalvageDraftFromClaimText(text);
    expect(body, isNotNull);
    expect(body!.length, greaterThanOrEqualTo(120));
    expect(body, contains('CAS shield'));
    expect(body.toLowerCase().contains('step sheet'), isFalse);
  });

  test('Visa filing and pre-departure briefing is submitText with a form', () {
    final def = JourneyCatalog.allTasks.firstWhere(
      (t) => t.id == 's3-learn-visa',
    );
    expect(def.kind, JourneyTaskKind.submitText);
    expect(def.title, contains('Visa filing'));
    expect(def.collectFields, isNotEmpty);
  });
}
