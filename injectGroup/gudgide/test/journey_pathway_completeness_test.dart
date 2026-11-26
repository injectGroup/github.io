import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/features/journey/journey_catalog.dart';
import 'package:gudgide/features/journey/journey_pathway_completeness.dart';

void main() {
  test('Student Worker Family Citizen are Journey-complete', () {
    for (final p in kJourneyCompletePathways) {
      expect(journeyPathwayDepth(p), JourneyPathwayDepth.journeyComplete);
      expect(isJourneyPathwayChatAssisted(p), isFalse);
    }
  });

  test('thin packs are Chat-assisted and see the honesty brief', () {
    for (final p in kChatAssistedPathways) {
      expect(journeyPathwayDepth(p), JourneyPathwayDepth.chatAssisted);
      expect(isJourneyPathwayChatAssisted(p), isTrue);
      final ids = JourneyCatalog.tasksFor(pathway: p).map((t) => t.id).toSet();
      expect(
        ids,
        contains('s1-chat-assisted-pathway'),
        reason: '${p.name} should see Chat-assisted brief',
      );
    }
    final student = JourneyCatalog.tasksFor(pathway: MigrationPathway.students)
        .map((t) => t.id)
        .toSet();
    expect(student, isNot(contains('s1-chat-assisted-pathway')));
  });

  test('depth audit covers every MigrationPathway', () {
    for (final p in MigrationPathway.values) {
      expect(
        kJourneyPathwayDepthAudit.containsKey(p.name),
        isTrue,
        reason: 'missing audit for ${p.name}',
      );
    }
  });
}
