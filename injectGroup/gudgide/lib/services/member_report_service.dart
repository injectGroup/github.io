import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:gudgide/core/member_report_rules.dart';
import 'package:gudgide/services/community_chat_service.dart';

/// Member reports and blocks for community chat (Apple guideline 1.2).
///
/// Reports go through the `reportChatMessage` callable, which creates the staff
/// case and emails the team. Blocks are a list on the member's own user doc, so
/// they survive reinstalls and follow the member across devices.
class MemberReportService {
  MemberReportService({
    FirebaseFunctions? functions,
    FirebaseFirestore? firestore,
  }) : _functionsOverride = functions,
       _firestoreOverride = firestore;

  final FirebaseFunctions? _functionsOverride;
  final FirebaseFirestore? _firestoreOverride;

  FirebaseFunctions get _functions =>
      _functionsOverride ?? FirebaseFunctions.instance;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  /// Throws when the report is not accepted, so the sheet can show a retry.
  Future<void> reportMessage({
    required String roomId,
    required String messageId,
    required MemberReportRule rule,
    required String note,
  }) async {
    await _functions.httpsCallable('reportChatMessage').call(<String, dynamic>{
      'roomId': roomId,
      'messageId': messageId,
      'ruleId': rule.ruleId,
      'note': note,
    });
  }

  /// Reports an AI guide reply. [reason] is a server-side key
  /// (`inaccurate`, `unsafe`, `offensive`, `other`). Throws when not accepted.
  Future<void> reportAiReply({
    required String replyText,
    required String reason,
    required String note,
  }) async {
    await _functions.httpsCallable('reportAiReply').call(<String, dynamic>{
      'replyText': replyText,
      'reason': reason,
      'note': note,
    });
  }

  /// Adds [targetUid] to the blocker's list. Idempotent.
  Future<void> blockMember({
    required String blockerUid,
    required String targetUid,
  }) async {
    await _firestore.collection('users').doc(blockerUid).set({
      'blockedUserIds': FieldValue.arrayUnion([targetUid]),
    }, SetOptions(merge: true));
  }

  Stream<Set<String>> watchBlockedIds(String uid) {
    return _firestore.collection('users').doc(uid).snapshots().map((snap) {
      final raw = snap.data()?['blockedUserIds'];
      if (raw is! List) return <String>{};
      return raw.whereType<String>().toSet();
    });
  }

  /// Messages the member should not see: their own reports and anyone they
  /// blocked. AI and system messages have their own author ids, so they are
  /// never removed by a block.
  static List<RoomMessage> visibleMessages(
    List<RoomMessage> messages, {
    required Set<String> blockedAuthorIds,
    required Set<String> hiddenMessageIds,
  }) {
    return messages
        .where(
          (m) =>
              !hiddenMessageIds.contains(m.id) &&
              !blockedAuthorIds.contains(m.authorId),
        )
        .toList();
  }
}
