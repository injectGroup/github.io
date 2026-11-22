import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/features/journey/journey_catalog.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/features/journey/journey_opening_script.dart';

void main() {
  test('opening beats are welcome, scope, then reply trigger', () {
    final def = JourneyCatalog.allTasks.firstWhere(
      (t) => t.id == 's1-learn-overview',
    );
    final beats = buildJourneyOpeningBeats(
      def: def,
      isBackfill: false,
    );
    expect(beats, hasLength(3));
    expect(beats[0].toLowerCase(), startsWith('welcome to'));
    // Why: overview introduces the platform, not just the task title.
    expect(beats[0], startsWith('Welcome to gudgide.'));
    expect(beats[0], contains('from deciding to go to settling in'));
    // Why: catalogue why is a full sentence — keep it intact as the scope beat.
    expect(beats[1], startsWith(def.whyItMatters.trim().substring(0, 12)));
    expect(beats[1].toLowerCase(), isNot(contains('we will you')));
    expect(beats[2], def.openingAsk);
    expect(beats[2].toLowerCase(), isNot(contains('mark as read')));
    expect(beats[2].toLowerCase(), isNot(contains('tap')));
  });

  test('shortlist openingAsk skips which-uni when institution is known', () {
    final def = JourneyCatalog.allTasks.firstWhere(
      (t) => t.id == 's1-students-school-apply',
    );
    final beats = buildJourneyOpeningBeats(
      def: def,
      isBackfill: false,
      knownProfile: const {'institution': 'Middlesex University'},
    );
    expect(beats[2].toLowerCase(), contains('middlesex'));
    expect(beats[2].toLowerCase(), isNot(contains('which universities')));
    expect(beats[2].toLowerCase(), contains('conditional'));
  });

  test('personaliseJourneyOpeningAsk returns null without known facts', () {
    final def = JourneyCatalog.allTasks.firstWhere(
      (t) => t.id == 's1-students-school-apply',
    );
    expect(
      personaliseJourneyOpeningAsk(def: def, knownProfile: const {}),
      isNull,
    );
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
      {'role': 'model', 'text': def.openingAsk!},
      {'role': 'user', 'text': 'My timeline is firm'},
    ];
    final healed = healJourneyOpeningBeats(
      history: history,
      def: def,
      isBackfill: false,
    );
    expect(healed[0]['text'], startsWith('Welcome to gudgide.'));
    expect(healed[3]['text'], 'My timeline is firm');
  });

  test('process map lists every stage and the overview step', () {
    final map = JourneyCatalog.processMapForCompanion(
      pathway: MigrationPathway.workers,
    );
    expect(map, contains('Stage 1 · First steps to travelling and living abroad'));
    expect(map, contains('How this journey works'));
    expect(map, contains('Stage 2 ·'));
  });

  test('self-funded checklist uses plain scope and scoped openingAsk', () {
    final def = JourneyCatalog.allTasks.firstWhere(
      (t) => t.id == 's2-funding-self',
    );
    final beats = buildJourneyOpeningBeats(
      def: def,
      isBackfill: false,
    );
    expect(beats[1].toLowerCase(), isNot(contains('runway')));
    expect(beats[1].toLowerCase(), contains('savings'));
    expect(beats[2], def.openingAsk);
    expect(beats[2].toLowerCase(), contains('exam'));
    expect(
      beats[2].toLowerCase(),
      isNot(contains('what is your answer for this step')),
    );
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
    expect(beats[2], 'Which funding option fits you best right now?');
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

  test('openingAsk preferred over kind fallback', () {
    final def = JourneyTaskDef(
      id: 'ask-test',
      stageId: 'stage-2',
      title: 'Ask test',
      whyItMatters: 'We need a clear plan.',
      kind: JourneyTaskKind.submitText,
      openingAsk: 'What deadlines are on your list?',
    );
    final beats = buildJourneyOpeningBeats(def: def, isBackfill: false);
    expect(beats[2], 'What deadlines are on your list?');
  });

  test('kind fallback used when openingAsk missing', () {
    final def = JourneyTaskDef(
      id: 'fallback-test',
      stageId: 'stage-3',
      title: 'Fallback',
      whyItMatters: 'We need a clear plan.',
      kind: JourneyTaskKind.submitText,
    );
    final beats = buildJourneyOpeningBeats(def: def, isBackfill: false);
    expect(beats[2], 'What is your answer for this step?');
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

  test('stage 1 and 2 tasks set openingAsk', () {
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
    // Why: mangled stem used the *old* why; heal by catalogue mismatch instead.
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
    expect(healed[2]['text'], def.openingAsk);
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
      {
        'role': 'model',
        'text': 'What is your answer for this step?',
      },
    ];
    final healed = healJourneyOpeningBeats(
      history: history,
      def: def,
      isBackfill: false,
    );
    expect(healed[0]['text'], 'Welcome to ${def.title}.');
    expect(healed[1]['text']!.toLowerCase(), isNot(contains('runway')));
    expect(healed[2]['text'], def.openingAsk);
  });

  test('backfill trigger asks for timeline', () {
    final def = JourneyTaskDef(
      id: 'backfill-test',
      stageId: 'stage-1',
      title: 'Backfill',
      whyItMatters: 'We need a rough timeline.',
      kind: JourneyTaskKind.submitText,
      openingAsk: 'What is already booked?',
    );
    final beats = buildJourneyOpeningBeats(
      def: def,
      isBackfill: true,
    );
    expect(beats[0].toLowerCase(), contains('catching up'));
    expect(beats[1], 'We need a rough timeline.');
    expect(beats[2].toLowerCase(), contains('weeks or months'));
    expect(beats[2].toLowerCase(), isNot(contains('tap')));
  });

  test('submitFile trigger asks for upload', () {
    final def = JourneyCatalog.allTasks.firstWhere(
      (t) => t.kind == JourneyTaskKind.submitFile,
    );
    final beats = buildJourneyOpeningBeats(
      def: def,
      isBackfill: false,
    );
    expect(beats[2].toLowerCase(), contains('upload'));
    expect(beats[2].toLowerCase(), isNot(contains('tap')));
  });

  test('each kind trigger is a short question without sheet CTA', () {
    final samples = <JourneyTaskKind, JourneyTaskDef>{};
    for (final t in JourneyCatalog.allTasks) {
      samples.putIfAbsent(t.kind, () => t);
    }
    for (final entry in samples.entries) {
      final beats = buildJourneyOpeningBeats(
        def: entry.value,
        isBackfill: false,
      );
      final trigger = beats[2].toLowerCase();
      expect(trigger, isNot(contains('tap ')), reason: '${entry.key}');
      expect(trigger, isNot(contains('mark as read')), reason: '${entry.key}');
      expect(trigger, isNot(contains('submit for a check')),
          reason: '${entry.key}');
      expect(
        trigger.contains('?') || trigger.contains('upload'),
        isTrue,
        reason: '${entry.key} should ask or request',
      );
    }
  });
}
