import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// Staff-wide Admin activity inbox (`adminNotifications`).
class AdminNotificationService {
  AdminNotificationService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  Stream<QuerySnapshot<Map<String, dynamic>>> _noticeSnapshots({int limit = 40}) {
    return _db
        .collection('adminNotifications')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots();
  }

  Stream<List<AdminActivityNotice>> watchInbox({int limit = 40}) {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      return _noticeSnapshots(limit: limit).map(
        (snap) => snap.docs
            .map((d) => AdminActivityNotice.fromDoc(d))
            .toList(growable: false),
      );
    }
    // Why: nest notice snapshots under the watermark so new alerts and Mark
    // all read both refresh the Alerts window without a one-shot get().
    return _db.collection('users').doc(uid).snapshots().asyncExpand((userSnap) {
      final readAt = _readAtFromUser(userSnap.data());
      return _noticeSnapshots(limit: limit).map(
        (snap) => snap.docs
            .map((d) => AdminActivityNotice.fromDoc(d, readAt: readAt))
            .toList(growable: false),
      );
    });
  }

  /// Unread admin alerts relative to this user's `adminNotifReadAt` watermark.
  Stream<List<AdminActivityNotice>> watchUnreadInbox({int limit = 40}) {
    return watchInbox(limit: limit).map(
      (items) => items.where((n) => n.isUnread).toList(growable: false),
    );
  }

  Stream<int> watchUnreadCount() {
    return watchUnreadInbox().map((items) => items.length);
  }

  Future<void> markAllRead() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;
    try {
      await _db.collection('users').doc(uid).set(
        {
          'adminNotifReadAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    } catch (e) {
      if (kDebugMode) debugPrint('adminNotif markAllRead failed: $e');
      rethrow;
    }
  }

  static DateTime _readAtFromUser(Map<String, dynamic>? data) {
    final readAt = data?['adminNotifReadAt'];
    if (readAt is Timestamp) return readAt.toDate();
    return DateTime.fromMillisecondsSinceEpoch(0);
  }
}

class AdminActivityNotice {
  const AdminActivityNotice({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.deepLink,
    this.createdAt,
    this.sourceId,
    this.priority,
    this.isUnread = true,
  });

  final String id;
  final String type;
  final String title;
  final String body;
  final String deepLink;
  final DateTime? createdAt;
  final String? sourceId;

  /// `high` / `normal` / `low` when the writer set severity (e.g. deletions).
  final String? priority;
  final bool isUnread;

  factory AdminActivityNotice.fromDoc(
    QueryDocumentSnapshot<Map<String, dynamic>> doc, {
    DateTime? readAt,
  }) {
    final data = doc.data();
    final created = data['createdAt'];
    final createdAt = created is Timestamp ? created.toDate() : null;
    final watermark = readAt ?? DateTime.fromMillisecondsSinceEpoch(0);
    final unread = createdAt == null || createdAt.isAfter(watermark);
    final priorityRaw = '${data['priority'] ?? ''}'.trim().toLowerCase();
    final priority = priorityRaw == 'high' ||
            priorityRaw == 'normal' ||
            priorityRaw == 'low'
        ? priorityRaw
        : null;
    return AdminActivityNotice(
      id: doc.id,
      type: '${data['type'] ?? 'admin'}',
      title: '${data['title'] ?? 'Admin update'}',
      body: '${data['body'] ?? ''}',
      deepLink: '${data['deepLink'] ?? 'admin.dashboard'}',
      createdAt: createdAt,
      sourceId: data['sourceId']?.toString(),
      priority: priority,
      isUnread: unread,
    );
  }
}
