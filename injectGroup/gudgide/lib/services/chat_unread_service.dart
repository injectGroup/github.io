import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/services/community_chat_service.dart';

String _chatUnreadErrorDetail(Object e) {
  if (e is FirebaseException) {
    final msg = (e.message ?? '').trim();
    return msg.isEmpty ? e.code : '${e.code} $msg';
  }
  return '$e';
}

/// Pure unread decision — keep in step with `functions/lib/chatRoomActivity.js`.
@visibleForTesting
bool chatRoomIsUnread({
  DateTime? lastMessageAt,
  String? lastMessageAuthorId,
  DateTime? lastReadAt,
  String? viewerUid,
}) {
  if (lastMessageAt == null || lastReadAt == null) return false;
  if (!lastMessageAt.isAfter(lastReadAt)) return false;
  final author = (lastMessageAuthorId ?? '').trim();
  final self = (viewerUid ?? '').trim();
  if (author.isNotEmpty && self.isNotEmpty && author == self) return false;
  return true;
}

/// Unread message count for a room pill (capped at 99).
///
/// Falls back to `1` when the room is unread but `messageCount` is not
/// backfilled yet (rooms that existed before the seq field shipped).
@visibleForTesting
int chatRoomUnreadCount({
  DateTime? lastMessageAt,
  String? lastMessageAuthorId,
  DateTime? lastReadAt,
  String? viewerUid,
  int? messageCount,
  int? lastReadMessageCount,
}) {
  if (!chatRoomIsUnread(
    lastMessageAt: lastMessageAt,
    lastMessageAuthorId: lastMessageAuthorId,
    lastReadAt: lastReadAt,
    viewerUid: viewerUid,
  )) {
    return 0;
  }
  final total = messageCount;
  final readThrough = lastReadMessageCount;
  if (total != null && readThrough != null) {
    final delta = total - readThrough;
    // Why: seq caught up means read even if lastMessageAt slightly outruns
    // lastReadAt (clock / write ordering). Returning 1 here stuck badges.
    if (delta <= 0) return 0;
    return delta > 99 ? 99 : delta;
  }
  return 1;
}

/// Format a room unread count for badge labels (`99+` when capped).
@visibleForTesting
String formatChatUnreadLabel(int count) {
  if (count <= 0) return '';
  if (count > 99) return '99+';
  return '$count';
}

/// Unread that should drive Chat nav + app-icon / OS badge totals.
///
/// Why: Free keeps Plus-locked Lounge/Journey tiles in the picker as teasers,
/// but those rooms cannot be opened — counting them left a permanent `1` on
/// Chat and the launcher even when the inbox was empty
/// ([docs/design/chat-unread-and-refresh.md](docs/design/chat-unread-and-refresh.md)).
@visibleForTesting
int actionableChatUnreadTotal({
  required Map<String, int> byRoom,
  required bool isPlus,
  String corridor = 'UK',
}) {
  var total = 0;
  for (final entry in byRoom.entries) {
    final count = entry.value;
    if (count <= 0) continue;
    final roomId = entry.key;
    if (isPrivateAiRoomId(roomId)) {
      total += count;
      continue;
    }
    final room = chatRoomById(roomId, corridor: corridor);
    if (room == null) {
      // Why: unknown ids still count — better a brief badge than a missed cue.
      total += count;
      continue;
    }
    if (!canOpenCommunityTranscript(room: room, isPlus: isPlus)) continue;
    total += count;
  }
  if (total > 99) return 99;
  return total;
}

/// Highest-unread openable room (stable tie-break by id). Null when none.
@visibleForTesting
String? primaryActionableUnreadRoomId({
  required Map<String, int> byRoom,
  required bool isPlus,
  String corridor = 'UK',
}) {
  String? bestId;
  var bestCount = 0;
  for (final entry in byRoom.entries) {
    final count = entry.value;
    if (count <= 0) continue;
    final roomId = entry.key;
    if (!isPrivateAiRoomId(roomId)) {
      final room = chatRoomById(roomId, corridor: corridor);
      if (room == null) continue;
      if (!canOpenCommunityTranscript(room: room, isPlus: isPlus)) continue;
    }
    if (bestId == null ||
        count > bestCount ||
        (count == bestCount && roomId.compareTo(bestId) < 0)) {
      bestId = roomId;
      bestCount = count;
    }
  }
  return bestId;
}

/// Whether first-run watermark baseline may write `chatReadState` rows.
///
/// Why: room activity can arrive before read watermarks; baselining too early
/// stamps `lastReadAt` onto a fresh `lastMessageAt` and clears the Chat badge.
@visibleForTesting
bool chatUnreadShouldBaseline({
  required bool alreadyBaselined,
  required bool readsReady,
  required int roomSnapCount,
  required int roomIdCount,
}) {
  if (alreadyBaselined) return false;
  if (!readsReady) return false;
  if (roomSnapCount < roomIdCount) return false;
  return true;
}

class _ReadWatermark {
  const _ReadWatermark({this.lastReadAt, this.lastReadMessageCount});

  final DateTime? lastReadAt;
  final int? lastReadMessageCount;
}

/// Chat-tab unread: room activity vs per-room read watermarks.
///
/// Why: Lounge traffic stays off the Profile notification inbox
/// (`docs/design/chat-unread-and-refresh.md`).
class ChatUnreadService {
  ChatUnreadService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  String? get _uid => _auth.currentUser?.uid;

  CollectionReference<Map<String, dynamic>> _readCol(String uid) =>
      _db.collection('users').doc(uid).collection('chatReadState');

  DocumentReference<Map<String, dynamic>> _readRef(String uid, String roomId) =>
      _readCol(uid).doc(roomId);

  /// Per-room unread message counts for accessible Lounge + Journey rooms.
  Stream<Map<String, int>> watchUnreadByRoom({
    required Corridor corridor,
    required bool isPlus,
  }) {
    final uid = _uid;
    if (uid == null) return Stream.value(const {});

    final rooms = CommunityChatService().roomsFor(corridor, isPlus: isPlus);
    final roomIds = rooms.map((r) => r.id).toList(growable: false);
    if (roomIds.isEmpty) return Stream.value(const {});

    late StreamController<Map<String, int>> controller;
    final roomSubs =
        <StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>>[];
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? readSub;
    var roomSnap = <String, Map<String, dynamic>>{};
    var readSnap = <String, _ReadWatermark>{};
    var baselined = false;
    // Why: room snapshots can arrive before chatReadState. Baselining then
    // would stamp lastReadAt to a brand-new lastMessageAt and wipe the badge
    // the member never saw (especially when a StreamBuilder recreates this
    // watch on every Chat rebuild).
    var readsReady = false;

    void emit() {
      if (controller.isClosed) return;
      final out = <String, int>{};
      for (final id in roomIds) {
        final data = roomSnap[id];
        if (data == null) continue;
        final watermark = readSnap[id];
        final count = chatRoomUnreadCount(
          lastMessageAt: _asDate(data['lastMessageAt']),
          lastMessageAuthorId: data['lastMessageAuthorId']?.toString(),
          lastReadAt: watermark?.lastReadAt,
          viewerUid: uid,
          messageCount: _asInt(data['messageCount']),
          lastReadMessageCount: watermark?.lastReadMessageCount,
        );
        if (count > 0) out[id] = count;
      }
      controller.add(Map<String, int>.unmodifiable(out));
    }

    Future<void> baselineMissing() async {
      if (!chatUnreadShouldBaseline(
        alreadyBaselined: baselined,
        readsReady: readsReady,
        roomSnapCount: roomSnap.length,
        roomIdCount: roomIds.length,
      )) {
        return;
      }
      baselined = true;
      final batch = _db.batch();
      var writes = 0;
      for (final id in roomIds) {
        if (readSnap[id]?.lastReadAt != null) continue;
        final room = roomSnap[id];
        final lastAt =
            _asDate(room?['lastMessageAt']) ?? DateTime.now().toUtc();
        final seq = _asInt(room?['messageCount']) ?? 0;
        batch.set(_readRef(uid, id), {
          'lastReadAt': Timestamp.fromDate(lastAt.toUtc()),
          'lastReadMessageCount': seq,
        });
        readSnap[id] = _ReadWatermark(
          lastReadAt: lastAt,
          lastReadMessageCount: seq,
        );
        writes++;
      }
      if (writes == 0) {
        emit();
        return;
      }
      try {
        await batch.commit();
      } catch (e) {
        debugPrint('chat_unread_baseline_failed: ${e.runtimeType}');
      }
      emit();
    }

    controller = StreamController<Map<String, int>>.broadcast(
      onListen: () {
        for (final id in roomIds) {
          roomSubs.add(
            _db.collection('chatRooms').doc(id).snapshots().listen((snap) {
              if (snap.exists) {
                roomSnap[id] = snap.data() ?? {};
              } else {
                roomSnap[id] = {};
              }
              unawaited(baselineMissing());
              emit();
            }, onError: (Object e) {
              debugPrint(
                'chat_unread_room_failed id=$id: ${_chatUnreadErrorDetail(e)}',
              );
              roomSnap[id] = {};
              emit();
            }),
          );
        }
        readSub = _readCol(uid).snapshots().listen((snap) {
          readSnap = {
            for (final d in snap.docs)
              d.id: _ReadWatermark(
                lastReadAt: _asDate(d.data()['lastReadAt']),
                lastReadMessageCount: _asInt(d.data()['lastReadMessageCount']),
              ),
          };
          readsReady = true;
          unawaited(baselineMissing());
          emit();
        }, onError: (Object e) {
          debugPrint(
            'chat_unread_reads_failed: ${_chatUnreadErrorDetail(e)}',
          );
          // Why: still allow baseline of missing watermarks so a rules/network
          // blip does not leave the member without any read state forever.
          readsReady = true;
          unawaited(baselineMissing());
          if (!controller.isClosed) controller.add(const {});
        });
      },
      onCancel: () async {
        for (final sub in roomSubs) {
          await sub.cancel();
        }
        roomSubs.clear();
        await readSub?.cancel();
      },
    );

    return controller.stream;
  }

  /// Count of accessible rooms with newer foreign activity than the watermark.
  Stream<int> watchUnreadRoomCount({
    required Corridor corridor,
    required bool isPlus,
  }) {
    return watchUnreadByRoom(corridor: corridor, isPlus: isPlus)
        .map((byRoom) => byRoom.length);
  }

  /// Advances the watermark so Chat badges clear for [roomId].
  Future<void> markRoomRead(
    String roomId, {
    DateTime? at,
    int? messageCount,
  }) async {
    final uid = _uid;
    final id = roomId.trim();
    if (uid == null || id.isEmpty) return;
    final when = (at ?? DateTime.now()).toUtc();
    var seq = messageCount;
    if (seq == null) {
      try {
        final snap = await _db.collection('chatRooms').doc(id).get();
        seq = _asInt(snap.data()?['messageCount']) ?? 0;
      } catch (e) {
        debugPrint('chat_mark_read_seq_failed room=$id: ${e.runtimeType}');
        seq = 0;
      }
    }
    try {
      await _readRef(uid, id).set({
        'lastReadAt': Timestamp.fromDate(when),
        'lastReadMessageCount': seq,
      });
    } catch (e) {
      debugPrint('chat_mark_read_failed room=$id: ${e.runtimeType}');
    }
  }

  static DateTime? _asDate(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }

  static int? _asInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return null;
  }
}
