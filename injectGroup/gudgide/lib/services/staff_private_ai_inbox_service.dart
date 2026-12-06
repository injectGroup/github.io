import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:gudgide/services/community_chat_service.dart';

/// One staff-engaged member Private AI thread for the Admin Safety inbox.
@immutable
class StaffPrivateAiInboxThread {
  const StaffPrivateAiInboxThread({
    required this.roomId,
    required this.ownerUid,
    required this.corridor,
    this.lastMessageAt,
    this.lastMessageAuthorId,
    this.staffEngagedAt,
  });

  final String roomId;
  final String ownerUid;
  final String corridor;
  final DateTime? lastMessageAt;
  final String? lastMessageAuthorId;
  final DateTime? staffEngagedAt;

  /// True when the latest room activity is from the member (needs staff eyes).
  bool get awaitingStaff {
    final author = (lastMessageAuthorId ?? '').trim();
    if (author.isEmpty) return false;
    return author == ownerUid;
  }
}

/// Pure parse for inbox rows — keep in step with `chatRooms` PAI meta stamps.
@visibleForTesting
StaffPrivateAiInboxThread? staffPrivateAiInboxThreadFromMap(
  String roomId,
  Map<String, dynamic>? data,
) {
  if (data == null) return null;
  if (data['staffEngaged'] != true && data['staffEngagedAt'] == null) {
    return null;
  }
  final ownerFromField = '${data['ownerUid'] ?? ''}'.trim();
  final ownerFromId = privateAiOwnerUid(roomId)?.trim() ?? '';
  final ownerUid =
      ownerFromField.isNotEmpty ? ownerFromField : ownerFromId;
  if (ownerUid.isEmpty) return null;
  if (!isPrivateAiRoomId(roomId)) return null;

  DateTime? asDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }

  final corridorRaw = '${data['corridor'] ?? 'UK'}'.trim().toUpperCase();
  return StaffPrivateAiInboxThread(
    roomId: roomId,
    ownerUid: ownerUid,
    corridor: corridorRaw == 'NG' ? 'NG' : 'UK',
    lastMessageAt: asDate(data['lastMessageAt']),
    lastMessageAuthorId: '${data['lastMessageAuthorId'] ?? ''}'.trim().isEmpty
        ? null
        : '${data['lastMessageAuthorId']}'.trim(),
    staffEngagedAt: asDate(data['staffEngagedAt']),
  );
}

/// Admin Safety inbox: member Private AI rooms where staff has engaged.
class StaffPrivateAiInboxService {
  StaffPrivateAiInboxService({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  /// Live list of engaged PAI rooms, newest activity first.
  Stream<List<StaffPrivateAiInboxThread>> watchEngaged({int limit = 40}) {
    return _db
        .collection('chatRooms')
        .where('kind', isEqualTo: 'private_ai')
        .where('staffEngaged', isEqualTo: true)
        .orderBy('lastMessageAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) {
      final rows = <StaffPrivateAiInboxThread>[];
      for (final doc in snap.docs) {
        final row = staffPrivateAiInboxThreadFromMap(doc.id, doc.data());
        if (row != null) rows.add(row);
      }
      return rows;
    });
  }
}
