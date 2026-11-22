import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/features/journey/journey_catalog.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/features/journey/journey_opening_script.dart';

void main() {
  test('opening beats are welcome then scope — LLM hosts questions', () {
    final def = JourneyCatalog.allTasks.firstWhere(
      (t) => t.id == 's1-learn-overview',
    );
    final beats = buildJourneyOpeningBeats(
      def: def,
      isBackfill: false,
    );
    expect(beats, hasLength(2));
    expect(beats[0].toLowerCase(), startsWith('welcome to'));
    // Why: overview introduces the platform, not just the task title.
    expect(beats[0], startsWith('Welcome to gudgide.'));
    expect(beats[0], contains('from deciding to go to settling in'));
    // Why: catalogue why is a full sentence — keep it intact as the scope beat.
    expect(beats[1], startsWith(def.whyItMatters.trim().substring(0, 12)));
    expect(beats[1].toLowerCase(), isNot(contains('we will you')));
    // Why: catalogue openingAsk is LLM fuel — never a canned third beat.
    expect(beats, isNot(contains(def.openingAsk)));
    expect(beats[1].toLowerCase(), isNot(contains('mark as read')));
    expect(beats[1].toLowerCase(), isNot(contains('tap')));
  });

  test('personaliseJourneyOpeningAsk still fuels shortlist gap hints', () {
    final def = JourneyCatalog.allTasks.firstWhere(
      (t) => t.id == 's1-students-school-apply',
    );
    final hint = personaliseJourneyOpeningAsk(
      def: def,
      knownProfile: const {'institution': 'Middlesex University'},
    );
    expect(hint!.toLowerCase(), contains('middlesex'));
    expect(hint.toLowerCase(), isNot(contains('which universities')));
    expect(
      personaliseJourneyOpeningAsk(def: def, knownProfile: const {}),
      isNull,
    );
  });

  test('journeyNeedsHostBootstrap after welcome and scope only', () {
    final def = JourneyCatalog.allTasks.firstWhere(
      (t) => t.id == 's1-learn-overview',
    );
    final beats = buildJourneyOpeningBeats(def: def, isBackfill: false);
    final history = [
      for (final b in beats) {'role': 'model', 'text': b},
    ];
    expect(journeyNeedsHostBootstrap(history), isTrue);
    history.add({'role': 'model', 'text': 'How firm is your timeline?'});
    expect(journeyNeedsHostBootstrap(history), isFalse);
    history.add({'role': 'user', 'text': 'One month'});
    expect(journeyNeedsHostBootstrap(history), isFalse);
  });

  test('backfill keeps the default welcome, not the platform intro', () {
    final def = JourneyCatalog.allTasks.firstWhere(
      (t) => t.id == 's1-learn-overview',
    );
    final beats = buildJourneyOpeningBeats(def: def, isBackfill: true);
    expect(beats[0].toLowerCase(), contains('catching up'));
  });

  test('reopen heals a stale overview welcome to the platform intro', () {
    final def = JourneyCatalog.allTasks.firstWhere(
      (t) => t.id == 's1-learn-overview',
    );
    final history = [
      {'role': 'model', 'text': 'Welcome to How this journey works.'},
      {'role': 'model', 'text': def.whyItMatters},
      {'role': 'user', 'text': 'My timeline is firm'},
    ];
    final healed = healJourneyOpeningBeats(
      history: history,
      def: def,
      isBackfill: false,
    );
    expect(healed[0]['text'], startsWith('Welcome to gudgide.'));
    expect(healed[2]['text'], 'My timeline is firm');
  });

  test('heal drops legacy canned openingAsk before user replies', () {
    final def = JourneyCatalog.allTasks.firstWhere(
      (t) => t.id == 's1-students-school-apply',
    );
    final history = [
      {'role': 'model', 'text': 'Welcome to ${def.title}.'},
      {'role': 'model', 'text': def.whyItMatters},
      {'role': 'model', 'text': def.openingAsk!},
    ];
    final healed = healJourneyOpeningBeats(
      history: history,
      def: def,
      isBackfill: false,
    );
    expect(healed, hasLength(2));
    expect(journeyNeedsHostBootstrap(healed), isTrue);
  });

  test('process map lists every stage and the overview step', () {
    final map = JourneyCatalog.processMapForCompanion(
      pathway: MigrationPathway.workers,
    );
    expect(map, contains('Stage 1 · First steps to travelling and living abroad'));
    expect(map, contains('How this journey works'));
    expect(map, contains('Stage 2 ·'));
  });

  test('self-funded checklist uses plain scope without canned ask beat', () {
    final def = JourneyCatalog.allTasks.firstWhere(
      (t) => t.id == 's2-funding-self',
    );
    final beats = buildJourneyOpeningBeats(
      def: def,
      isBackfill: false,
    );
    expect(beats, hasLength(2));
    expect(beats[1].toLowerCase(), isNot(contains('runway')));
    expect(beats[1].toLowerCase(), contains('savings'));
    expect(beats, isNot(contains(def.openingAsk)));
  });

  test('savings calculator scope keeps why sentence intact', () {
    final def = JourneyCatalog.allTasks.firstWhere(
      (t) => t.id == 's2-budget-calculator',
    );
    final beats = buildJourneyOpeningBeats(
      def: def,
      isBackfill: false,
    );
    expect(
      beats[1],
      'Your savings timeline shows whether you can pay your own way soon, '
      'or need a longer savings and sponsorship plan.',
    );
    expect(beats[1].toLowerCase(), isNot(contains('we will your')));
    expect(beats, hasLength(2));
  });

  test('scope includes learnBody when present', () {
    final def = JourneyCatalog.allTasks.firstWhere(
      (t) => t.id == 's1-learn-overview',
    );
    final body = def.learnBody;
    expect(body, isNotNull);
    final beats = buildJourneyOpeningBeats(
      def: def,
      isBackfill: false,
    );
    expect(beats[1], contains(body!.split(' ').take(3).join(' ')));
  });

  test('empty why falls back to we-will stem', () {
    final def = JourneyTaskDef(
      id: 'empty-why',
      stageId: 'stage-1',
      title: 'Empty',
      whyItMatters: '   ',
      kind: JourneyTaskKind.learn,
    );
    final beats = buildJourneyOpeningBeats(
      def: def,
      isBackfill: false,
    );
    expect(
      beats[1].toLowerCase(),
      startsWith('in this step we will'),
    );
  });

  test('catalogue scope beats never force we-will onto sentence subjects', () {
    final broken = RegExp(
      r'we will (your|our|the|a|an|this|that|these|those|if|when|without|'
      r'spouses|course|sponsor|high-demand|in-country|birth|exceptional|'
      r'documents|holiday|mistakes|endorsement|family|temporary|emergency)',
      caseSensitive: false,
    );
    for (final t in JourneyCatalog.allTasks) {
      final beats = buildJourneyOpeningBeats(def: t, isBackfill: false);
      expect(beats, hasLength(2));
      expect(
        broken.hasMatch(beats[1]),
        isFalse,
        reason: '${t.id}: ${beats[1]}',
      );
      if (t.whyItMatters.trim().isNotEmpty) {
        expect(
          beats[1],
          contains(t.whyItMatters.trim().split(RegExp(r'\s+')).take(3).join(' ')),
          reason: t.id,
        );
      }
    }
  });

  test('stage 1 and 2 tasks still set openingAsk as LLM fuel', () {
    for (final t in JourneyCatalog.allTasks) {
      if (t.stageId != 'stage-1' && t.stageId != 'stage-2') continue;
      expect(
        t.openingAsk?.trim().isNotEmpty,
        isTrue,
        reason: t.id,
      );
    }
  });

  test('healJourneyOpeningBeats rewrites mangled second beat', () {
    final def = JourneyCatalog.allTasks.firstWhere(
      (t) => t.id == 's2-budget-calculator',
    );
    final legacyScope =
        'In this step we will your runway shows whether you can self-fund '
        'soon or need a longer capital plan.';
    expect(isLegacyForcedStemScopeBeat(legacyScope, def.whyItMatters), isFalse);
    final history = [
      {'role': 'model', 'text': 'Welcome to Relocation budget and runway calculator.'},
      {'role': 'model', 'text': legacyScope},
      {'role': 'model', 'text': 'Which option fits you best for this step?'},
      {'role': 'user', 'text': 'Self-funded'},
    ];
    final healed = healJourneyOpeningBeats(
      history: history,
      def: def,
      isBackfill: false,
    );
    expect(healed[0]['text'], 'Welcome to ${def.title}.');
    expect(healed[1]['text'], startsWith('Your savings timeline'));
    // Why: user already replied — leave the third model turn alone.
    expect(healed[2]['text'], 'Which option fits you best for this step?');
    expect(healed[3]['text'], 'Self-funded');
  });

  test('healJourneyOpeningBeats refreshes stale self-funded jargon', () {
    final def = JourneyCatalog.allTasks.firstWhere(
      (t) => t.id == 's2-funding-self',
    );
    final history = [
      {
        'role': 'model',
        'text': 'Welcome to Self-funded fast-track checklist.',
      },
      {
        'role': 'model',
        'text':
            'When runway covers most costs, prioritise exams and matching. '
            'Cover exam dates, agency or sponsor matching, and any deadline '
            'reminders you need.',
      },
    ];
    final healed = healJourneyOpeningBeats(
      history: history,
      def: def,
      isBackfill: false,
    );
    expect(healed[0]['text'], 'Welcome to ${def.title}.');
    expect(healed[1]!['text']!.toLowerCase(), contains('savings'));
    expect(healed[1]!['text']!.toLowerCase(), isNot(contains('runway')));
    expect(healed, hasLength(2));
    expect(journeyNeedsHostBootstrap(healed), isTrue);
  });

  test('host start message is a stable kickoff token', () {
    expect(kJourneyHostStartMessage, contains('[JOURNEY_HOST_START]'));
    expect(kJourneyFormUpdateMessage, contains('[JOURNEY_FORM_UPDATE]'));
  });
}
