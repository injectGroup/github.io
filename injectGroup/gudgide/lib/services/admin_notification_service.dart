import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:gudgide/core/ops_email_alert_prefs.dart';
import 'package:gudgide/services/ops_email_prefs_service.dart';

/// Staff-wide Admin activity inbox (`adminNotifications`).
///
/// Staff only see categories they enabled under Staff settings → Notifications.
/// Super admin with **no saved** `opsEmailAlerts` sees every row (and is
/// seeded all-on once); once prefs exist, the same toggles apply.
class AdminNotificationService {
  AdminNotificationService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    OpsEmailPrefsService? opsEmailPrefs,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance,
        _opsEmailPrefs = opsEmailPrefs ?? OpsEmailPrefsService();

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;
  final OpsEmailPrefsService _opsEmailPrefs;
  bool _seedAttempted = false;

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
    // Why: nest notice snapshots under the user doc so Mark all read, role,
    // and ops-email prefs all refresh the Alerts window without a one-shot get().
    return _db.collection('users').doc(uid).snapshots().asyncExpand((userSnap) {
      final data = userSnap.data();
      final readAt = _readAtFromUser(data);
      final roles = _rolesFromUser(data);
      final isSuperAdmin = roles.contains('superAdmin');
      final prefsSaved = hasSavedOpsEmailPrefs(data);
      // Why: seed from the Alerts path — Staff Settings is easy to miss, and
      // missing prefs previously emptied the super-admin bell overnight.
      if (isSuperAdmin && !prefsSaved && !_seedAttempted) {
        _seedAttempted = true;
        unawaited(_opsEmailPrefs.seedAllOnIfSuperAdminMissingPrefs());
      }
      final prefs = opsEmailPrefsWithDefaults(
        data?['opsEmailAlerts'] is Map
            ? Map<String, dynamic>.from(data!['opsEmailAlerts'] as Map)
            : null,
      );
      return _noticeSnapshots(limit: limit).map(
        (snap) {
          final all = snap.docs
              .map((d) => AdminActivityNotice.fromDoc(d, readAt: readAt))
              .toList(growable: false);
          if (isSuperAdmin && !prefsSaved) return all;
          return all
              .where(
                (n) => staffMaySeeAdminNoticeCategory(
                  prefs: prefs,
                  category: n.category,
                ),
              )
              .toList(growable: false);
        },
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

  static List<String> _rolesFromUser(Map<String, dynamic>? data) {
    final raw = data?['roles'];
    if (raw is! List) return const [];
    return raw.map((e) => '$e'.trim()).where((e) => e.isNotEmpty).toList();
  }
}

class AdminActivityNotice {
  const AdminActivityNotice({
    required this.id,
    required this.type,
    required this.category,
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

  /// Ops-prefs category id (`signup`, `payment`, …) used for staff filtering.
  final String category;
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
    final type = '${data['type'] ?? 'admin'}';
    final storedCategory = '${data['category'] ?? ''}'.trim();
    final category = storedCategory.isNotEmpty
        ? adminNoticeCategoryForType(storedCategory)
        : adminNoticeCategoryForType(type);
    return AdminActivityNotice(
      id: doc.id,
      type: type,
      category: category,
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
