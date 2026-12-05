import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/journey/journey_opening_script.dart';

void main() {
  test('strips published-rules footer from companion prose', () {
    const raw =
        'Lock your move-in date in writing.\n\n'
        'This is information about published rules, not personalised immigration advice.';
    expect(
      scrubJourneyDisclaimerFooterText(raw),
      'Lock your move-in date in writing.',
    );
  });

  test('strips published-rules footer before Suggested draft blocks', () {
    const raw =
        'Continue when ready.\n\n'
        'This is information about published rules, not personalised immigration advice.\n\n'
        '—\nSuggested draft:\nMove-in date confirmed.';
    final next = scrubJourneyDisclaimerFooterText(raw);
    expect(next.contains('published rules'), isFalse);
    expect(next.contains('Suggested draft:'), isTrue);
    expect(next.contains('Continue when ready.'), isTrue);
  });

  test('replaces offline immigration disclaimer dumps with short recovery', () {
    const raw =
        'AI offline. Showing cached factual guidance. Travel logistics — '
        'biometrics/TB appointments and pre-departure planning. Case-specific '
        'immigration advice needs a regulated adviser.';
    expect(
      scrubJourneyDisclaimerFooterText(raw),
      kJourneyOfflineRecoveryCopy,
    );
  });

  test('clears GOV.UK irreversible-payments AI verification boilerplate', () {
    const raw =
        'Verified for Journey task \'Find halls or first student housing\' '
        '(pathway=students, corridor=nigeria). Re-check live GOV.UK / partner '
        'rules before irreversible payments. If rules change, re-open this '
        'task for a fresh audit.';
    expect(scrubJourneyAiAuditFeedback(raw), isEmpty);
    expect(scrubJourneyAiAuditFeedback('Briefing acknowledged.'),
        'Briefing acknowledged.');
    // Why: legacy freeze copy stranded members — rewrite to a resubmit path.
    expect(
      scrubJourneyAiAuditFeedback(
        'This looks like a request for personalised immigration advice. '
        'Automation is paused — use an adviser regulated by the Immigration '
        'Advice Authority for your own case.',
      ),
      contains('Submit for a check again'),
    );
  });

  test('heals model turns in companion history', () {
    final healed = healJourneyDisclaimerFooters(
      history: [
        {
          'role': 'model',
          'text':
              'Here is your next step.\n\n'
              'This is information about published rules, not personalised immigration advice.',
        },
        {'role': 'user', 'text': 'ok'},
      ],
    );
    expect(healed.singleWhere((t) => t['role'] == 'model')['text'],
        'Here is your next step.');
    expect(healed.any((t) => t['role'] == 'user'), isTrue);
  });
}
