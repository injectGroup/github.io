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

  test('Visa filing and pre-departure briefing is submitText with a form', () {
    final def = JourneyCatalog.allTasks.firstWhere(
      (t) => t.id == 's3-learn-visa',
    );
    expect(def.kind, JourneyTaskKind.submitText);
    expect(def.title, contains('Visa filing'));
    expect(def.collectFields, isNotEmpty);
  });
}
