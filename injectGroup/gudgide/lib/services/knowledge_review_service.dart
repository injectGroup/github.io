import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

/// Staff review of Tier 1 corpus changes (ISO HITL).
class KnowledgeReviewService {
  KnowledgeReviewService({
    FirebaseFunctions? functions,
    FirebaseFirestore? firestore,
  })  : _functions = functions ?? FirebaseFunctions.instance,
        _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFunctions _functions;
  final FirebaseFirestore _db;

  /// Pending Tier 1 knowledge docs awaiting Approve / Leave for now.
  Stream<List<PendingKnowledgeReview>> watchPendingReviews({int limit = 40}) {
    // Why: the watcher now keeps a changed source `active` and marks the open
    // review with reviewState; `status == pending_review` is still read for
    // documents (and Tier 2 price jumps) written before that change.
    return _db
        .collection('ragCorpus')
        .where(
          Filter.or(
            Filter('reviewState', isEqualTo: 'pending'),
            Filter('status', isEqualTo: 'pending_review'),
          ),
        )
        .limit(limit)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map(PendingKnowledgeReview.fromDoc)
              .toList(growable: false),
        );
  }

  Future<KnowledgeReviewActionResult> approve({
    required String documentId,
    String collection = 'ragCorpus',
  }) async {
    try {
      final callable = _functions.httpsCallable('approveKnowledgeDoc');
      final response = await callable.call(<String, dynamic>{
        'documentId': documentId,
        'collection': collection,
      });
      final data = Map<String, dynamic>.from(response.data as Map? ?? {});
      return KnowledgeReviewActionResult(
        ok: data['ok'] == true,
        message: data['ok'] == true
            ? 'Approved — chat can use the updated guidance.'
            : 'Approve did not complete.',
      );
    } on FirebaseFunctionsException catch (e) {
      if (kDebugMode) {
        debugPrint('approveKnowledgeDoc failed: ${e.code} ${e.message}');
      }
      return KnowledgeReviewActionResult(
        ok: false,
        message: e.message ?? e.code,
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('approveKnowledgeDoc failed: $e');
      }
      return const KnowledgeReviewActionResult(
        ok: false,
        message: 'Could not approve. Try again.',
      );
    }
  }

  Future<KnowledgeReviewActionResult> leaveForNow({
    required String documentId,
    String collection = 'ragCorpus',
    String? escalationId,
  }) async {
    try {
      final callable = _functions.httpsCallable('deferKnowledgeReview');
      final response = await callable.call(<String, dynamic>{
        'documentId': documentId,
        'collection': collection,
        if (escalationId != null && escalationId.isNotEmpty)
          'escalationId': escalationId,
      });
      final data = Map<String, dynamic>.from(response.data as Map? ?? {});
      return KnowledgeReviewActionResult(
        ok: data['ok'] == true,
        message: data['ok'] == true
            ? 'Left for now — we keep the last approved version.'
            : 'Could not defer this review.',
      );
    } on FirebaseFunctionsException catch (e) {
      if (kDebugMode) {
        debugPrint('deferKnowledgeReview failed: ${e.code} ${e.message}');
      }
      return KnowledgeReviewActionResult(
        ok: false,
        message: e.message ?? e.code,
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('deferKnowledgeReview failed: $e');
      }
      return const KnowledgeReviewActionResult(
        ok: false,
        message: 'Could not defer. Try again.',
      );
    }
  }
}

class KnowledgeReviewActionResult {
  const KnowledgeReviewActionResult({
    required this.ok,
    this.message,
  });

  final bool ok;
  final String? message;
}

class PendingKnowledgeReview {
  const PendingKnowledgeReview({
    required this.id,
    required this.title,
    required this.plainEnglish,
    required this.changeSummary,
    this.sourceUrl,
    this.pendingFetchedAt,
    this.deferredAt,
  });

  final String id;
  final String title;
  final String plainEnglish;
  final String changeSummary;
  final String? sourceUrl;
  final DateTime? pendingFetchedAt;
  final DateTime? deferredAt;

  bool get wasDeferred => deferredAt != null;

  factory PendingKnowledgeReview.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    final title = (data['title'] ?? doc.id).toString().trim();
    final url = (data['url'] ?? data['sourceUrl'] ?? '').toString().trim();
    final plain = (data['pendingPlainEnglish'] ?? '').toString().trim();
    final change = (data['pendingChangeSummary'] ?? '').toString().trim();
    return PendingKnowledgeReview(
      id: doc.id,
      title: title.isEmpty ? doc.id : title,
      plainEnglish: plain.isNotEmpty
          ? plain
          : 'An official guidance page we use for advice has changed: “$title”. '
              'We have not updated the app yet — chat still uses the last approved version.',
      changeSummary: change.isNotEmpty
          ? change
          : (url.isNotEmpty
              ? 'Open the official page to compare: $url'
              : 'Open the official source to compare the new wording.'),
      sourceUrl: url.isEmpty ? null : url,
      pendingFetchedAt: _asDate(data['pendingFetchedAt']),
      deferredAt: _asDate(data['staffDeferredAt']),
    );
  }

  static DateTime? _asDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }
}
