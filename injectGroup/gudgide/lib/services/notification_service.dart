import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:gudgide/features/notifications/notification_models.dart';

/// Client surface for the in-app notification inbox (testable without Firebase).
abstract class NotificationInboxClient {
  Stream<NotificationMeta> watchMeta();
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
    try {
      await _functions
          .httpsCallable('markNotificationsRead')
          .call(<String, dynamic>{
        'ids': cleaned,
      });
    } catch (e) {
      debugPrint('markNotificationsRead failed: $e');
      rethrow;
    }
  }

  @override
  Future<void> markAllRead() async {
    try {
      await _functions
          .httpsCallable('markNotificationsRead')
          .call(<String, dynamic>{
        'all': true,
      });
    } catch (e) {
      debugPrint('markNotificationsRead(all) failed: $e');
      rethrow;
    }
  }

  @override
  Future<void> deleteIds(List<String> ids) async {
    final cleaned =
        ids.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    if (cleaned.isEmpty) return;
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
