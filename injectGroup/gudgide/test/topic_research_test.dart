import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/admin/research_freshness.dart';
import 'package:gudgide/services/knowledge_library_service.dart';
import 'package:gudgide/services/topic_research_service.dart';

void main() {
  final now = DateTime.utc(2026, 11, 20, 12);

  group('researchFreshness', () {
    test('never researched', () {
      expect(
        researchFreshness(researched: false, nextDue: null, now: now),
        ResearchFreshness.notResearched,
      );
    });

    test('fresh, due soon and overdue around the review date', () {
      ResearchFreshness at(Duration fromNow) => researchFreshness(
        researched: true,
        nextDue: now.add(fromNow),
        now: now,
      );
      expect(at(const Duration(days: 30)), ResearchFreshness.fresh);
      expect(at(const Duration(days: 2)), ResearchFreshness.dueSoon);
      expect(at(const Duration(hours: 1)), ResearchFreshness.dueSoon);
      expect(at(Duration.zero), ResearchFreshness.overdue);
      expect(at(const Duration(days: -3)), ResearchFreshness.overdue);
    });

    test('researched with no review date counts as overdue', () {
      expect(
        researchFreshness(researched: true, nextDue: null, now: now),
        ResearchFreshness.overdue,
      );
    });
  });

  group('TopicResearch.fromMap', () {
    test('reads a full brief', () {
      final r = TopicResearch.fromMap('visa', {
        'brief': {
          'summary': 'How the route works.',
          'keyFacts': [
            {'fact': 'Apply online.', 'asOf': '2026-11'},
            {'fact': 'No date given'},
            {'asOf': 'missing fact is dropped'},
          ],
          'commonQuestions': ['How long?', ' '],
          'pitfalls': ['Fake agents'],
          'corridorNotes': 'Nigerian passport needs a visa.',
          'whatChangesOften': 'Fees.',
          'whatChangedSinceLast': 'No material change',
        },
        'sources': [
          {'title': 'GOV.UK', 'url': 'https://www.gov.uk/x'},
          {'title': 'no url'},
        ],
        'isoTier': 1,
        'cycleDays': 7,
        'researchVersion': 3,
        'researchedAt': Timestamp.fromDate(now),
        'nextResearchAt': Timestamp.fromDate(now.add(const Duration(days: 7))),
      });
      expect(r.researched, isTrue);
      expect(r.keyFacts.map((f) => f.asOf), ['2026-11', 'unconfirmed']);
      expect(r.commonQuestions, ['How long?']);
      expect(r.sources.single.url, 'https://www.gov.uk/x');
      expect(r.isoTier, 1);
      expect(r.cycleDays, 7);
      expect(r.researchVersion, 3);
      expect(
        r.nextResearchAt!.isAtSameMomentAs(now.add(const Duration(days: 7))),
        isTrue,
      );
      expect(r.lastError, isNull);
    });

    test('a failed first attempt has no brief but keeps the error', () {
      final r = TopicResearch.fromMap('atas', {
        'lastError': 'no_search_grounding',
      });
      expect(r.researched, isFalse);
      expect(r.lastError, 'no_search_grounding');
      expect(r.keyFacts, isEmpty);
    });
  });

  test('KnowledgeSource.fromMap falls back to sourceUrl and fetchedAt', () {
    final s = KnowledgeSource.fromMap('doc1', {
      'title': ' UK visas ',
      'sourceUrl': 'https://www.gov.uk/browse/visas-immigration',
      'isoTier': 1,
      'status': 'pending_review',
      'fetchedAt': Timestamp.fromDate(now),
    });
    expect(s.title, 'UK visas');
    expect(s.url, 'https://www.gov.uk/browse/visas-immigration');
    expect(s.pendingReview, isTrue);
    expect(s.lastVerifiedAt!.isAtSameMomentAs(now), isTrue);
    expect(s.nextReviewDate, isNull);
  });

  test('KnowledgeSource flags an open review from reviewState', () {
    final waiting = KnowledgeSource.fromMap('doc2', {
      'title': 'Skilled Worker visa',
      'status': 'active',
      'reviewState': 'pending',
    });
    final settled = KnowledgeSource.fromMap('doc3', {
      'title': 'Student visa',
      'status': 'active',
    });
    expect(waiting.pendingReview, isTrue);
    expect(settled.pendingReview, isFalse);
  });
}
