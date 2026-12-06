import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:gudgide/features/notifications/notification_models.dart';
import 'package:gudgide/services/device_os_notifications.dart';

/// Client surface for the in-app notification inbox (testable without Firebase).
abstract class NotificationInboxClient {
  Stream<NotificationMeta> watchMeta();

  /// Live unread length from inbox rows — counts down as each item is read.
  Stream<int> watchUnreadCount({int limit = 50});
  Stream<List<AppNotification>> watchInbox({int limit = 50});
  Future<void> markRead(String id);
  Future<void> markReadIds(List<String> ids);
  Future<void> markAllRead();
  Future<void> deleteIds(List<String> ids);
}

/// Firestore + callable access for the in-app notification inbox.
class NotificationService implements NotificationInboxClient {
  NotificationService({
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
    FirebaseAuth? auth,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _functions = functions ?? FirebaseFunctions.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;
  final FirebaseAuth _auth;

  String? get _uid => _auth.currentUser?.uid;

  CollectionReference<Map<String, dynamic>> _col(String uid) =>
      _db.collection('users').doc(uid).collection('notifications');

  DocumentReference<Map<String, dynamic>> _metaRef(String uid) => _db
      .collection('users')
      .doc(uid)
      .collection('notificationMeta')
      .doc('state');

  @override
  Stream<NotificationMeta> watchMeta() {
    final uid = _uid;
    if (uid == null) {
      return Stream.value(const NotificationMeta());
    }
    return _metaRef(uid).snapshots().map((snap) {
      return NotificationMeta.fromFirestore(snap.data());
    });
  }

  @override
  Stream<int> watchUnreadCount({int limit = 50}) {
    // Why: derive from rows so the strip/badge countdown matches each mark-read
    // even when notificationMeta drifted from historical increment races.
    return watchInbox(limit: limit).map(
      (items) => items.where((e) => e.isUnread).length,
    );
  }

  @override
  Stream<List<AppNotification>> watchInbox({int limit = 50}) {
    final uid = _uid;
    if (uid == null) return Stream.value(const []);
    return _col(uid)
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) {
      return snap.docs
          .map((d) => AppNotification.fromFirestore(d.id, d.data()))
          .toList();
    });
  }

  /// One-shot inbox load for pull-to-refresh (stream already stays live).
  Future<List<AppNotification>> loadInboxOnce({int limit = 50}) async {
    final uid = _uid;
    if (uid == null) return const [];
    final snap = await _col(uid)
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .get();
    return snap.docs
        .map((d) => AppNotification.fromFirestore(d.id, d.data()))
        .toList();
  }

  @override
  Future<void> markRead(String id) async {
    await markReadIds([id]);
  }

  @override
  Future<void> markReadIds(List<String> ids) async {
    final cleaned =
        ids.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    if (cleaned.isEmpty) return;
    // Why: stamp readAt locally first so the gold strip / list countdown
    // drops by one per read without waiting on the callable round-trip.
    // Callable still runs to recount notificationMeta safely.
    await _optimisticStampReadAt(cleaned);
    // Why: cancel the matching native iOS/Android NC row so the OS counter
    // drops with each read (stable id = inbox doc id).
    unawaited(DeviceOsNotifications.instance.dismissInboxOsAlerts(cleaned));
    // Why: do not block swipe/tap dismiss on the callable — optimistic stamp
    // already updated the inbox stream; meta recount can finish in background.
    unawaited(_callMarkNotificationsRead(ids: cleaned));
  }

  @override
  Future<void> markAllRead() async {
    // Why: clear visible unread rows immediately; callable reconciles meta.
    await _optimisticStampAllUnread();
    unawaited(DeviceOsNotifications.instance.clearInboxOsAlerts());
    unawaited(_callMarkNotificationsRead(all: true));
  }

  Future<void> _callMarkNotificationsRead({
    List<String>? ids,
    bool all = false,
  }) async {
    try {
      final payload = <String, dynamic>{
        if (all) 'all': true,
      };
      if (ids != null) payload['ids'] = ids;
      await _functions
          .httpsCallable('markNotificationsRead')
          .call(payload);
    } catch (e) {
      debugPrint('markNotificationsRead failed: $e');
    }
  }

  Future<void> _optimisticStampReadAt(List<String> ids) async {
    final uid = _uid;
    if (uid == null || ids.isEmpty) return;
    try {
      final batch = _db.batch();
      final now = FieldValue.serverTimestamp();
      for (final id in ids) {
        batch.update(_col(uid).doc(id), {'readAt': now});
      }
      await batch.commit();
    } catch (e) {
      debugPrint('optimistic markRead stamp failed: $e');
    }
  }

  Future<void> _optimisticStampAllUnread() async {
    final uid = _uid;
    if (uid == null) return;
    try {
      final snap =
          await _col(uid).where('readAt', isNull: true).limit(200).get();
      if (snap.docs.isEmpty) return;
      final batch = _db.batch();
      final now = FieldValue.serverTimestamp();
      for (final doc in snap.docs) {
        batch.update(doc.reference, {'readAt': now});
      }
      await batch.commit();
    } catch (e) {
      debugPrint('optimistic markAllRead stamp failed: $e');
    }
  }

  @override
  Future<void> deleteIds(List<String> ids) async {
    final cleaned =
        ids.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    if (cleaned.isEmpty) return;
    unawaited(DeviceOsNotifications.instance.dismissInboxOsAlerts(cleaned));
    // Why: delete is Functions-only; callers hide the row optimistically and
    // await this only when they need success/failure (swipe uses background).
    try {
      await _functions
          .httpsCallable('deleteNotifications')
          .call(<String, dynamic>{
        'ids': cleaned,
      });
    } catch (e) {
      debugPrint('deleteNotifications failed: $e');
      rethrow;
    }
  }
}
