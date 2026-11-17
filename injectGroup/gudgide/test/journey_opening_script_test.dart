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
      primaryLabel: 'Mark as read',
    );
    expect(beats, hasLength(3));
    expect(beats[0].toLowerCase(), startsWith('welcome to'));
    expect(beats[0], contains(def.title));
    expect(beats[1].toLowerCase(), startsWith('in this step we will'));
    // Why: scope lowercases the first letter of whyItMatters after the stem.
    final whyWords = def.whyItMatters.split(RegExp(r'\s+'));
    expect(whyWords.length, greaterThan(2));
    expect(beats[1].toLowerCase(), contains(whyWords[1].toLowerCase()));
    expect(beats[2].toLowerCase(), contains('reply'));
    expect(beats[2], contains('Mark as read'));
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
      primaryLabel: 'Mark as read',
    );
    expect(beats[1], contains(body!.split(' ').take(3).join(' ')));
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
      primaryLabel: 'Save my timeline',
    );
    expect(beats[0].toLowerCase(), contains('catching up'));
    expect(beats[2].toLowerCase(), contains('weeks or months'));
  });

  test('submitFile trigger asks for upload', () {
    final def = JourneyCatalog.allTasks.firstWhere(
      (t) => t.kind == JourneyTaskKind.submitFile,
    );
    final beats = buildJourneyOpeningBeats(
      def: def,
      isBackfill: false,
      primaryLabel: 'Submit for a check',
    );
    expect(beats[2].toLowerCase(), contains('upload'));
  });
}
