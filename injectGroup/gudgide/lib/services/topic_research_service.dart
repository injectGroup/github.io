import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:gudgide/services/knowledge_review_service.dart';

/// Staff access to the AI research briefs under each chat topic.
///
/// Briefs live in `topicResearch/{tag}` (staff read only, written by Functions);
/// see docs/design/topic-research.md.
class TopicResearchService {
  TopicResearchService({
    FirebaseFunctions? functions,
    FirebaseFirestore? firestore,
  }) : _functions = functions ?? FirebaseFunctions.instance,
       _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFunctions _functions;
  final FirebaseFirestore _db;

  /// All stored briefs by topic tag. Topics never researched have no entry.
  Stream<Map<String, TopicResearch>> watchAll() {
    return _db
        .collection('topicResearch')
        .snapshots()
        .map(
          (snap) => {
            for (final doc in snap.docs)
              doc.id: TopicResearch.fromMap(doc.id, doc.data()),
          },
        );
  }

  /// Researches one topic now (staff callable; the daily job does the rest).
  Future<KnowledgeReviewActionResult> refresh(String tag) async {
    try {
      final response = await _functions
          .httpsCallable('refreshTopicResearch')
          .call(<String, dynamic>{'tag': tag});
      final data = Map<String, dynamic>.from(response.data as Map? ?? {});
      final ok = data['ok'] == true;
      return KnowledgeReviewActionResult(
        ok: ok,
        message: ok
            ? 'Researched #$tag.'
            : 'Research did not finish. The previous brief is kept. '
                      '${data['error'] ?? ''}'
                  .trim(),
      );
    } on FirebaseFunctionsException catch (e) {
      if (kDebugMode) {
        debugPrint('refreshTopicResearch failed: ${e.code} ${e.message}');
      }
      return KnowledgeReviewActionResult(
        ok: false,
        message: e.message ?? e.code,
      );
    } catch (e) {
      if (kDebugMode) debugPrint('refreshTopicResearch failed: $e');
      return const KnowledgeReviewActionResult(
        ok: false,
        message: 'Could not start research. Try again.',
      );
    }
  }
}

class ResearchFact {
  const ResearchFact({required this.fact, required this.asOf});

  final String fact;
  final String asOf;
}

class ResearchSource {
  const ResearchSource({required this.title, required this.url});

  final String title;
  final String url;
}

/// One topic's stored research, or just the attempt state when it failed.
class TopicResearch {
  const TopicResearch({
    required this.tag,
    this.summary,
    this.keyFacts = const [],
    this.commonQuestions = const [],
    this.pitfalls = const [],
    this.corridorNotes,
    this.whatChangesOften,
    this.whatChangedSinceLast,
    this.sources = const [],
    this.isoTier,
    this.cycleDays,
    this.researchVersion,
    this.researchedAt,
    this.nextResearchAt,
    this.lastError,
  });

  final String tag;
  final String? summary;
  final List<ResearchFact> keyFacts;
  final List<String> commonQuestions;
  final List<String> pitfalls;
  final String? corridorNotes;
  final String? whatChangesOften;
  final String? whatChangedSinceLast;
  final List<ResearchSource> sources;
  final int? isoTier;
  final int? cycleDays;
  final int? researchVersion;
  final DateTime? researchedAt;
  final DateTime? nextResearchAt;

  /// Why the last attempt failed (the previous brief, if any, is still shown).
  final String? lastError;

  bool get researched => (summary ?? '').isNotEmpty;

  factory TopicResearch.fromMap(String tag, Map<String, dynamic> data) {
    final brief = data['brief'] is Map
        ? Map<String, dynamic>.from(data['brief'] as Map)
        : const <String, dynamic>{};
    return TopicResearch(
      tag: tag,
      summary: _text(brief['summary']),
      keyFacts: [
        for (final f in _list(brief['keyFacts']))
          if (f is Map && _text(f['fact']) != null)
            ResearchFact(
              fact: _text(f['fact'])!,
              asOf: _text(f['asOf']) ?? 'unconfirmed',
            ),
      ],
      commonQuestions: _strings(brief['commonQuestions']),
      pitfalls: _strings(brief['pitfalls']),
      corridorNotes: _text(brief['corridorNotes']),
      whatChangesOften: _text(brief['whatChangesOften']),
      whatChangedSinceLast: _text(brief['whatChangedSinceLast']),
      sources: [
        for (final s in _list(data['sources']))
          if (s is Map && _text(s['url']) != null)
            ResearchSource(
              title: _text(s['title']) ?? _text(s['url'])!,
              url: _text(s['url'])!,
            ),
      ],
      isoTier: (data['isoTier'] as num?)?.toInt(),
      cycleDays: (data['cycleDays'] as num?)?.toInt(),
      researchVersion: (data['researchVersion'] as num?)?.toInt(),
      researchedAt: _date(data['researchedAt']),
      nextResearchAt: _date(data['nextResearchAt']),
      lastError: _text(data['lastError']),
    );
  }

  static String? _text(dynamic v) {
    final s = v?.toString().trim() ?? '';
    return s.isEmpty ? null : s;
  }

  static List<dynamic> _list(dynamic v) => v is List ? v : const [];

  static List<String> _strings(dynamic v) => [
    for (final item in _list(v))
      if (_text(item) != null) _text(item)!,
  ];

  static DateTime? _date(dynamic v) {
    if (v is Timestamp) return v.toDate();
    if (v is DateTime) return v;
    return null;
  }
}
