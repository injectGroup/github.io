import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/journey/journey_form_reveal.dart';

void main() {
  test('claims prepared draft / review and save unlock the form', () {
    expect(
      companionTextClaimsFormDraftReady(
        'I have prepared your complete CAS prep draft so you can review and save it.',
      ),
      isTrue,
    );
    expect(
      companionTextClaimsFormDraftReady(
        'Your draft is ready in Your answer on this Journey step.',
      ),
      isTrue,
    );
    expect(
      companionTextClaimsFormDraftReady('Shall we dig into this step?'),
      isFalse,
    );
  });

  test('Suggested draft block is salvaged from chat text', () {
    const text = 'Here you go.\n\n—\nSuggested draft:\nLine one\nLine two';
    expect(companionSuggestedDraftFromText(text), 'Line one\nLine two');
    expect(companionSuggestedDraftFromText('No block here'), isNull);
  });

  test('process ready from stageComplete, autofill, or chat claim', () {
    expect(
      companionProcessReadyFromSignals(stageComplete: true),
      isTrue,
    );
    expect(
      companionProcessReadyFromSignals(
        stageComplete: false,
        autofillText: 'Draft body',
      ),
      isTrue,
    );
    expect(
      companionProcessReadyFromSignals(
        stageComplete: false,
        modelText: 'I prepared a draft for you to review and save.',
      ),
      isTrue,
    );
    expect(
      companionProcessReadyFromSignals(
        stageComplete: false,
        modelText: 'What is your course name?',
      ),
      isFalse,
    );
  });
}
