import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/services/community_chat_service.dart';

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

  /// Count of accessible rooms with newer foreign activity than the watermark.
  Stream<int> watchUnreadRoomCount({
    required Corridor corridor,
    required bool isPlus,
  }) {
    final uid = _uid;
    if (uid == null) return Stream.value(0);

    final rooms = CommunityChatService().roomsFor(corridor, isPlus: isPlus);
    final roomIds = rooms.map((r) => r.id).toList(growable: false);
    if (roomIds.isEmpty) return Stream.value(0);

    late StreamController<int> controller;
    final roomSubs = <StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>>[];
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? readSub;
    var roomSnap = <String, Map<String, dynamic>>{};
    var readSnap = <String, DateTime?>{};
    var baselined = false;

    void emit() {
      if (controller.isClosed) return;
      var count = 0;
      for (final id in roomIds) {
        final data = roomSnap[id];
        if (data == null) continue;
        final lastAt = _asDate(data['lastMessageAt']);
        final author = data['lastMessageAuthorId']?.toString();
        final lastRead = readSnap[id];
        if (chatRoomIsUnread(
          lastMessageAt: lastAt,
          lastMessageAuthorId: author,
          lastReadAt: lastRead,
          viewerUid: uid,
        )) {
          count++;
        }
      }
      controller.add(count);
    }

    Future<void> baselineMissing() async {
      if (baselined) return;
      // Why: wait until every room doc has been seen once so we do not
      // baseline against an empty lastMessageAt and then miss older activity.
      if (roomSnap.length < roomIds.length) return;
      baselined = true;
      final batch = _db.batch();
      var writes = 0;
      for (final id in roomIds) {
        if (readSnap[id] != null) continue;
        final lastAt =
            _asDate(roomSnap[id]?['lastMessageAt']) ?? DateTime.now().toUtc();
        batch.set(_readRef(uid, id), {
          'lastReadAt': Timestamp.fromDate(lastAt.toUtc()),
        });
        readSnap[id] = lastAt;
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

    controller = StreamController<int>.broadcast(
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
              debugPrint('chat_unread_room_failed id=$id: ${e.runtimeType}');
              roomSnap[id] = {};
              emit();
            }),
          );
        }
        readSub = _readCol(uid).snapshots().listen((snap) {
          readSnap = {
            for (final d in snap.docs) d.id: _asDate(d.data()['lastReadAt']),
          };
          unawaited(baselineMissing());
          emit();
        }, onError: (Object e) {
          debugPrint('chat_unread_reads_failed: ${e.runtimeType}');
          if (!controller.isClosed) controller.add(0);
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

  /// Advances the watermark so the Chat badge clears for [roomId].
  Future<void> markRoomRead(String roomId, {DateTime? at}) async {
    final uid = _uid;
    final id = roomId.trim();
    if (uid == null || id.isEmpty) return;
    final when = (at ?? DateTime.now()).toUtc();
    try {
      await _readRef(uid, id).set({
        'lastReadAt': Timestamp.fromDate(when),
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
}
