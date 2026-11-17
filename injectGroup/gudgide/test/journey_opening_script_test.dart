import 'package:flutter_test/flutter_test.dart';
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
    expect(beats[0], contains(def.title));
    // Why: catalogue why is a full sentence — keep it intact as the scope beat.
    expect(beats[1], startsWith(def.whyItMatters.trim().substring(0, 12)));
    expect(beats[1].toLowerCase(), isNot(contains('we will you')));
    expect(
      beats[2],
      'Do you have any questions about this step, or are you ready to continue?',
    );
    expect(beats[2].toLowerCase(), isNot(contains('mark as read')));
    expect(beats[2].toLowerCase(), isNot(contains('tap')));
  });

  test('runway calculator scope keeps why sentence intact', () {
    final def = JourneyCatalog.allTasks.firstWhere(
      (t) => t.id == 's2-budget-calculator',
    );
    final beats = buildJourneyOpeningBeats(
      def: def,
      isBackfill: false,
    );
    expect(
      beats[1],
      'Your runway shows whether you can self-fund soon or need a longer '
      'capital plan.',
    );
    expect(beats[1].toLowerCase(), isNot(contains('we will your')));
    expect(beats[2], 'Which option fits you best for this step?');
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

  test('healLegacyJourneyOpeningScope rewrites mangled second beat', () {
    final def = JourneyCatalog.allTasks.firstWhere(
      (t) => t.id == 's2-budget-calculator',
    );
    final legacyScope =
        'In this step we will your runway shows whether you can self-fund '
        'soon or need a longer capital plan.';
    expect(isLegacyForcedStemScopeBeat(legacyScope, def.whyItMatters), isTrue);
    final history = [
      {'role': 'model', 'text': 'Welcome to ${def.title}.'},
      {'role': 'model', 'text': legacyScope},
      {'role': 'model', 'text': 'Which option fits you best for this step?'},
      {'role': 'user', 'text': 'Self-funded'},
    ];
    final healed = healLegacyJourneyOpeningScope(
      history: history,
      def: def,
      isBackfill: false,
    );
    expect(
      healed[1]['text'],
      'Your runway shows whether you can self-fund soon or need a longer '
      'capital plan.',
    );
    expect(healed[3]['text'], 'Self-funded');
  });

  test('backfill trigger asks for timeline', () {
    final def = JourneyTaskDef(
      id: 'backfill-test',
      stageId: 'stage-1',
      title: 'Backfill',
      whyItMatters: 'We need a rough timeline.',
      kind: JourneyTaskKind.submitText,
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
