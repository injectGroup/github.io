import 'package:cloud_firestore/cloud_firestore.dart';

/// Read-only view of the official sources the AI is grounded on (`ragCorpus`).
///
/// Why: the daily corpus watcher re-verifies each source; staff should see when
/// each was last checked and when it is next due.
class KnowledgeLibraryService {
  KnowledgeLibraryService({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  Stream<List<KnowledgeSource>> watchSources({int limit = 200}) {
    return _db
        .collection('ragCorpus')
        .limit(limit)
        .snapshots()
        .map(
          (snap) => [
            for (final doc in snap.docs)
              KnowledgeSource.fromMap(doc.id, doc.data()),
          ],
        );
  }
}

class KnowledgeSource {
  const KnowledgeSource({
    required this.id,
    required this.title,
    this.url,
    this.isoTier,
    this.status,
    this.lastVerifiedAt,
    this.nextReviewDate,
  });

  final String id;
  final String title;
  final String? url;
  final int? isoTier;
  final String? status;
  final DateTime? lastVerifiedAt;
  final DateTime? nextReviewDate;

  bool get pendingReview => status == 'pending_review';

  factory KnowledgeSource.fromMap(String id, Map<String, dynamic> data) {
    String? text(dynamic v) {
      final s = v?.toString().trim() ?? '';
      return s.isEmpty ? null : s;
    }

    DateTime? date(dynamic v) => v is Timestamp ? v.toDate() : null;

    return KnowledgeSource(
      id: id,
      title: text(data['title']) ?? id,
      url: text(data['url']) ?? text(data['sourceUrl']),
      isoTier: (data['isoTier'] as num?)?.toInt(),
      status: text(data['status']),
      lastVerifiedAt: date(data['lastVerifiedAt']) ?? date(data['fetchedAt']),
      nextReviewDate: date(data['nextReviewDate']),
    );
  }
}
