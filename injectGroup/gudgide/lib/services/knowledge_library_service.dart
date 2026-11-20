import 'package:cloud_firestore/cloud_firestore.dart';

/// Read-only view of everything the AI is grounded on: official sources
/// (`ragCorpus`), verified rules (`verifiedRules`), the cited-website allowlist
/// and the public directory.
///
/// Why: the daily corpus watcher re-verifies each source; staff should see when
/// each was last checked, when it is next due, and whether chat is using it.
class KnowledgeLibraryService {
  KnowledgeLibraryService({this._firestore});

  // Resolved on first use so a test double that overrides every stream never
  // needs Firebase to be initialised.
  final FirebaseFirestore? _firestore;
  FirebaseFirestore get _db => _firestore ?? FirebaseFirestore.instance;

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

  Stream<List<KnowledgeRule>> watchRules({int limit = 200}) {
    return _db
        .collection('verifiedRules')
        .limit(limit)
        .snapshots()
        .map(
          (snap) => [
            for (final doc in snap.docs) KnowledgeRule.fromMap(doc.id, doc.data()),
          ],
        );
  }

  /// Websites the AI may cite. Empty means the built-in defaults apply.
  Stream<List<String>> watchAllowlist() {
    return _db.collection('config').doc('aiAllowlist').snapshots().map((doc) {
      final domains = doc.data()?['domains'];
      return domains is List
          ? [for (final d in domains) d.toString()]
          : const <String>[];
    });
  }

  /// How many listings members can see in Discover right now.
  Stream<int> watchDirectoryCount() {
    return _db
        .collection('directoryListings')
        .snapshots()
        .map((snap) => snap.docs.length);
  }
}

/// Mirrors `isGroundable` in functions/lib/documentControl.js: chat only
/// answers from documents that are active and have been verified or approved.
bool _chatUses(Map<String, dynamic> data) {
  final status = (data['status']?.toString() ?? 'active').toLowerCase();
  if (status != 'active') return false;
  bool has(String key) => data[key] != null && data[key].toString().isNotEmpty;
  return has('approvedBy') || has('lastVerifiedAt') || has('fetchedAt');
}

class KnowledgeSource {
  const KnowledgeSource({
    required this.id,
    required this.title,
    this.url,
    this.isoTier,
    this.status,
    this.reviewState,
    this.lastVerifiedAt,
    this.nextReviewDate,
    this.chatUses = true,
  });

  final String id;
  final String title;
  final String? url;
  final int? isoTier;
  final String? status;
  final String? reviewState;
  final DateTime? lastVerifiedAt;
  final DateTime? nextReviewDate;

  /// Whether chat currently answers from this source.
  final bool chatUses;

  /// `status == pending_review` is the legacy marker, still set on Tier 2
  /// price jumps; `reviewState` is how the watcher flags a Tier 1 change now.
  bool get pendingReview =>
      reviewState == 'pending' || status == 'pending_review';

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
      reviewState: text(data['reviewState']),
      lastVerifiedAt: date(data['lastVerifiedAt']) ?? date(data['fetchedAt']),
      nextReviewDate: date(data['nextReviewDate']),
      chatUses: _chatUses(data),
    );
  }
}

/// A verified rule (fee, lead time, limit) the AI quotes. Tier 2 rules come
/// from partners and carry their `partnerId`.
class KnowledgeRule {
  const KnowledgeRule({
    required this.id,
    required this.title,
    this.country,
    this.summary,
    this.sourceUrl,
    this.partnerId,
    this.status,
    this.isoTier,
    this.lastVerifiedAt,
    this.nextReviewDate,
    this.chatUses = true,
  });

  final String id;
  final String title;
  final String? country;
  final String? summary;
  final String? sourceUrl;
  final String? partnerId;
  final String? status;
  final int? isoTier;
  final DateTime? lastVerifiedAt;
  final DateTime? nextReviewDate;
  final bool chatUses;

  factory KnowledgeRule.fromMap(String id, Map<String, dynamic> data) {
    String? text(dynamic v) {
      final s = v?.toString().trim() ?? '';
      return s.isEmpty ? null : s;
    }

    DateTime? date(dynamic v) => v is Timestamp ? v.toDate() : null;

    return KnowledgeRule(
      id: id,
      title: text(data['ruleKey']) ?? id,
      country: text(data['country']),
      summary: text(data['summary']) ?? text(data['value']),
      sourceUrl: text(data['sourceUrl']),
      partnerId: text(data['partnerId']),
      status: text(data['status']),
      isoTier: (data['isoTier'] as num?)?.toInt(),
      lastVerifiedAt: date(data['lastVerifiedAt']),
      nextReviewDate: date(data['nextReviewDate']),
      chatUses: _chatUses(data),
    );
  }
}
