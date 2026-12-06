import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:gudgide/services/moderation_flags_service.dart';

/// Staff queue for HITL / AI-reply / knowledge escalations (non member_report).
class EscalationQueueService {
  EscalationQueueService({
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _functions = functions ?? FirebaseFunctions.instance;

  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;

  /// Open escalations that are not member reports. Missing `kind` → treated as HITL.
  Stream<List<StaffEscalationCase>> watchOpenNonMember({int limit = 50}) {
    return _db
        .collection('escalations')
        .where('status', isEqualTo: 'open')
        .limit(limit)
        .snapshots()
        .map((snap) {
      final cases = snap.docs
          .map(StaffEscalationCase.fromDoc)
          .where((c) => c.kind != 'member_report')
          .toList();
      cases.sort(
        (a, b) => (b.createdAt ?? DateTime(0)).compareTo(
          a.createdAt ?? DateTime(0),
        ),
      );
      return cases;
    });
  }

  /// Closes the case. When [replyText] is set and the case has a member,
  /// Functions posts that reply into their Private AI (inbox notification).
  Future<AdminOpsResult> resolve({
    required String caseId,
    String status = 'closed',
    String note = '',
    String replyText = '',
  }) async {
    try {
      final response =
          await _functions.httpsCallable('resolveEscalation').call({
        'caseId': caseId,
        'status': status,
        'note': note,
        if (replyText.trim().isNotEmpty) 'replyText': replyText.trim(),
      });
      final data = Map<String, dynamic>.from(response.data as Map? ?? {});
      return AdminOpsResult(ok: data['ok'] == true);
    } on FirebaseFunctionsException catch (e) {
      if (kDebugMode) {
        debugPrint('resolveEscalation failed: ${e.code} ${e.message}');
      }
      return AdminOpsResult(ok: false, message: e.message ?? e.code);
    } catch (e) {
      return AdminOpsResult(ok: false, message: '$e');
    }
  }
}

class StaffEscalationCase {
  const StaffEscalationCase({
    required this.id,
    required this.kind,
    required this.reason,
    required this.userId,
    required this.snippet,
    this.createdAt,
    this.user = const {},
  });

  final String id;
  final String kind;
  final String reason;
  final String userId;
  final String snippet;
  final DateTime? createdAt;

  /// Denormalised briefing from `writeEscalation` (ops + contact; filter in UI).
  final Map<String, dynamic> user;

  factory StaffEscalationCase.fromDoc(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    final kindRaw = '${data['kind'] ?? ''}'.trim();
    final created = data['createdAt'];
    final user = data['user'] is Map
        ? Map<String, dynamic>.from(data['user'] as Map)
        : const <String, dynamic>{};
    return StaffEscalationCase(
      id: doc.id,
      kind: kindRaw.isEmpty ? 'hitl' : kindRaw,
      reason: '${data['reason'] ?? kindRaw}',
      userId: '${data['userId'] ?? ''}',
      snippet:
          '${data['transcriptSnippet'] ?? data['snippet'] ?? data['messageText'] ?? ''}',
      createdAt: created is Timestamp ? created.toDate() : null,
      user: user,
    );
  }
}
