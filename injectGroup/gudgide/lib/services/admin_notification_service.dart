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

  Stream<List<AdminActivityNotice>> watchInbox({int limit = 40}) {
    return _db
        .collection('adminNotifications')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((d) => AdminActivityNotice.fromDoc(d))
              .toList(growable: false),
        );
  }

  /// Unread admin alerts relative to this user's `adminNotifReadAt` watermark.
  ///
  /// Why: Profile inbox only shows unread rows; Admin Alerts screen matches that.
  Stream<List<AdminActivityNotice>> watchUnreadInbox({int limit = 40}) {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return Stream.value(const []);
    return _db.collection('users').doc(uid).snapshots().asyncMap((userSnap) async {
      final readAt = userSnap.data()?['adminNotifReadAt'];
      final readAtDate = readAt is Timestamp
          ? readAt.toDate()
          : DateTime.fromMillisecondsSinceEpoch(0);
      final snap = await _db
          .collection('adminNotifications')
          .orderBy('createdAt', descending: true)
          .limit(limit)
          .get();
      return snap.docs
          .map(AdminActivityNotice.fromDoc)
          .where((n) {
            final at = n.createdAt;
            return at == null || at.isAfter(readAtDate);
          })
          .toList(growable: false);
    });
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
  });

  final String id;
  final String type;
  final String title;
  final String body;
  final String deepLink;
  final DateTime? createdAt;
  final String? sourceId;

  factory AdminActivityNotice.fromDoc(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    final created = data['createdAt'];
    return AdminActivityNotice(
      id: doc.id,
      type: '${data['type'] ?? 'admin'}',
      title: '${data['title'] ?? 'Admin update'}',
      body: '${data['body'] ?? ''}',
      deepLink: '${data['deepLink'] ?? 'admin.dashboard'}',
      createdAt: created is Timestamp ? created.toDate() : null,
      sourceId: data['sourceId']?.toString(),
    );
  }
}
