import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

/// Staff queue for member reports on community chat messages.
///
/// The AI first pass (functions `reviewMemberReport`) sets [MemberReportCase.aiStatus]
/// and, when it hides a message, [MemberReportCase.aiApplied]. Staff confirm or
/// override the message visibility with `setMemberReportOutcome`.
class MemberReportReviewService {
  MemberReportReviewService({
    FirebaseFunctions? functions,
    FirebaseFirestore? firestore,
  })  : _functions = functions ?? FirebaseFunctions.instance,
        _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFunctions _functions;
  final FirebaseFirestore _db;

  /// Open member reports, newest first. Filters on `kind` and `status` only,
  /// so no composite index is needed.
  Stream<List<MemberReportCase>> watchOpenCases({int limit = 40}) {
    return _db
        .collection('escalations')
        .where('kind', isEqualTo: 'member_report')
        .where('status', isEqualTo: 'open')
        .limit(limit)
        .snapshots()
        .map((snap) {
      final cases = snap.docs.map(MemberReportCase.fromDoc).toList();
      cases.sort(
        (a, b) => (b.createdAt ?? DateTime(0)).compareTo(
          a.createdAt ?? DateTime(0),
        ),
      );
      return cases;
    });
  }

  Future<MemberReportOutcomeResult> setOutcome({
    required String caseId,
    required MemberReportAction action,
    String note = '',
  }) async {
    try {
      final callable = _functions.httpsCallable('setMemberReportOutcome');
      final response = await callable.call(<String, dynamic>{
        'caseId': caseId,
        'action': action.wire,
        'note': note,
      });
      final data = Map<String, dynamic>.from(response.data as Map? ?? {});
      return MemberReportOutcomeResult(
        ok: data['ok'] == true,
        message: switch (action) {
          MemberReportAction.show => 'Kept visible. Case closed.',
          MemberReportAction.hide => 'Hidden for members. Case closed.',
        },
      );
    } on FirebaseFunctionsException catch (e) {
      if (kDebugMode) {
        debugPrint('setMemberReportOutcome failed: ${e.code} ${e.message}');
      }
      return MemberReportOutcomeResult(ok: false, message: e.message ?? e.code);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('setMemberReportOutcome failed: $e');
      }
      return const MemberReportOutcomeResult(
        ok: false,
        message: 'Could not save the decision. Try again.',
      );
    }
  }
}

enum MemberReportAction {
  show('show'),
  hide('hide');

  const MemberReportAction(this.wire);

  /// Value the `setMemberReportOutcome` callable expects.
  final String wire;
}

class MemberReportOutcomeResult {
  const MemberReportOutcomeResult({required this.ok, this.message});

  final bool ok;
  final String? message;
}

class MemberReportCase {
  const MemberReportCase({
    required this.id,
    required this.ruleLabel,
    required this.roomId,
    required this.messageText,
    this.reporterNote = '',
    this.aiStatus,
    this.aiDecision,
    this.aiReason,
    this.aiApplied = false,
    this.createdAt,
  });

  final String id;
  final String ruleLabel;
  final String roomId;
  final String messageText;
  final String reporterNote;

  /// `ok`, `failed`, `skipped`, or null while the AI review is still running.
  final String? aiStatus;

  /// `keep` or `hide` when [aiStatus] is `ok`.
  final String? aiDecision;
  final String? aiReason;

  /// True when the AI hid the message itself.
  final bool aiApplied;
  final DateTime? createdAt;

  factory MemberReportCase.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    return MemberReportCase.fromData(doc.id, doc.data() ?? const {});
  }

  factory MemberReportCase.fromData(String id, Map<String, dynamic> data) {
    final ai = data['aiReview'] is Map
        ? Map<String, dynamic>.from(data['aiReview'] as Map)
        : const <String, dynamic>{};
    return MemberReportCase(
      id: id,
      ruleLabel: _text(data['ruleLabel'], fallback: _text(data['ruleId'], fallback: 'Reported')),
      roomId: _text(data['roomId']),
      messageText: _text(data['messageText'], fallback: '(message no longer available)'),
      reporterNote: _text(data['note']),
      aiStatus: _nullableText(ai['status']),
      aiDecision: _nullableText(ai['decision']),
      aiReason: _nullableText(ai['reason']),
      aiApplied: ai['applied'] == true,
      createdAt: _asDate(data['createdAt']),
    );
  }

  static String _text(dynamic value, {String fallback = ''}) {
    final text = (value ?? '').toString().trim();
    return text.isEmpty ? fallback : text;
  }

  static String? _nullableText(dynamic value) {
    final text = (value ?? '').toString().trim();
    return text.isEmpty ? null : text;
  }

  static DateTime? _asDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }
}
