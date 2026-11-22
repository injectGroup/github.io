import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/journey/journey_catalog.dart';
import 'package:gudgide/features/journey/journey_known_profile.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/features/journey/journey_opening_script.dart';

void main() {
  test('heuristic extracts Middlesex top-up and one-month visa window', () {
    const text =
        'I finished three years software development with Patech and will be '
        'doing a top up in Middlesex Uni London. I have one month to do visa '
        'interview, TB test etc';
    final hints = heuristicRelocationHintsFromText(text);
    expect(hints['institution'], contains('Middlesex'));
    expect(hints['course']?.toLowerCase(), contains('top'));
    expect(hints['timelineNote']?.toLowerCase(), contains('one month'));
  });

  test('known hints from sibling journey tasks personalise shortlist open', () {
    final overview = JourneyCatalog.allTasks.firstWhere(
      (t) => t.id == 's1-learn-overview',
    );
    final shortlist = JourneyCatalog.allTasks.firstWhere(
      (t) => t.id == 's1-students-school-apply',
    );
    final journey = JourneyProgress(
      tasks: [
        JourneyTaskState(
          id: overview.id,
          def: overview,
          companionHistory: [
            JourneyCompanionTurn(
              role: 'user',
              text:
                  'Doing a top up at Middlesex University after Patech. One month for visa interview and TB test.',
            ),
          ],
        ),
        JourneyTaskState(id: shortlist.id, def: shortlist),
      ],
    );
    final known = knownRelocationHintsFromJourney(
      journey,
      excludeTaskId: shortlist.id,
    );
    expect(known['institution'], contains('Middlesex'));
    final hint = personaliseJourneyOpeningAsk(
      def: shortlist,
      knownProfile: known,
    );
    expect(hint!.toLowerCase(), isNot(contains('which universities')));
    expect(hint.toLowerCase(), contains('middlesex'));
    final beats = buildJourneyOpeningBeats(
      def: shortlist,
      isBackfill: false,
      isFirstJourneyCompanion: false,
      knownProfile: known,
    );
    expect(beats, isEmpty);
    expect(
      journeyNeedsHostBootstrap(
        history: const [],
        companionHostStarted: false,
      ),
      isTrue,
    );
  });
}
