import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:gudgide/core/ops_email_alert_prefs.dart';
import 'package:gudgide/services/ops_email_prefs_service.dart';

/// Deep link for Knowledge HITL reviews (corpus watcher + writeEscalation).
const kAdminKnowledgeReviewsDeepLink = 'admin.knowledge.reviews';

/// Which shared Admin alert ids match a knowledge guidance page just opened.
///
/// Why: Alerts only mark-read on inbox tap; opening Review from Knowledge must
/// clear the same row. Match stored `documentId`, escalation `sourceId`, or
/// title/body text so older alerts without `documentId` still clear.
@visibleForTesting
List<String> adminKnowledgeReviewAlertIds({
  required Iterable<MapEntry<String, Map<String, dynamic>>> notices,
  required String documentId,
  String? title,
  Set<String> escalationSourceIds = const {},
}) {
  final docId = documentId.trim();
  if (docId.isEmpty) return const [];
  final titleNorm = (title ?? '').trim().toLowerCase();
  final out = <String>[];
  for (final entry in notices) {
    final data = entry.value;
    final deepLink = '${data['deepLink'] ?? ''}'.trim();
    if (deepLink != kAdminKnowledgeReviewsDeepLink) continue;
    final sid = '${data['sourceId'] ?? ''}'.trim();
    final body = '${data['body'] ?? ''}';
    final notifTitle = '${data['title'] ?? ''}';
    final storedDoc = '${data['documentId'] ?? ''}'.trim();
    final matchesDoc = storedDoc == docId || body.contains(docId);
    final matchesEsc = sid.isNotEmpty && escalationSourceIds.contains(sid);
    final matchesTitle = titleNorm.isNotEmpty &&
        (body.toLowerCase().contains(titleNorm) ||
            notifTitle.toLowerCase().contains(titleNorm));
    if (matchesDoc || matchesEsc || matchesTitle) {
      out.add(entry.key);
    }
  }
  return out;
}

/// Staff-wide Admin activity inbox (`adminNotifications`).
///
/// Staff only see categories they enabled under Staff settings → Notifications.
/// Super admin with **no saved** `opsEmailAlerts` sees every row (and is
/// seeded all-on once); once prefs exist, the same toggles apply.
///
/// Read / dismiss is per user on `users/{uid}` — the shared alert docs stay.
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
    // per-id read/dismiss, and ops-email prefs all refresh without a one-shot get().
    return _db.collection('users').doc(uid).snapshots().asyncExpand((userSnap) {
      final data = userSnap.data();
      final readAt = _readAtFromUser(data);
      final readIds = _idSetFromUser(data, 'adminNotifReadIds');
      final dismissedIds = _idSetFromUser(data, 'adminNotifDismissedIds');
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
              .map(
                (d) => AdminActivityNotice.fromDoc(
                  d,
                  readAt: readAt,
                  readIds: readIds,
                  dismissedIds: dismissedIds,
                ),
              )
              .where((n) => !n.isDismissed)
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

  /// Unread admin alerts relative to watermark + per-id read/dismiss sets.
  Stream<List<AdminActivityNotice>> watchUnreadInbox({int limit = 40}) {
    return watchInbox(limit: limit).map(
      (items) => items.where((n) => n.isUnread).toList(growable: false),
    );
  }

  Stream<int> watchUnreadCount() {
    return watchUnreadInbox().map((items) => items.length);
  }

  Future<void> markRead(String id) async {
    await markReadIds([id]);
  }

  Future<void> markReadIds(List<String> ids) async {
    final cleaned = ids
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList(growable: false);
    if (cleaned.isEmpty) return;
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;
    try {
      await _db.collection('users').doc(uid).set(
        {
          'adminNotifReadIds': FieldValue.arrayUnion(cleaned),
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    } catch (e) {
      if (kDebugMode) debugPrint('adminNotif markRead failed: $e');
      rethrow;
    }
  }

  /// Mark Admin Alerts that point at this Knowledge review page as read.
  ///
  /// Why: opening Review from the Knowledge filter must clear the bell the
  /// same way tapping the row in Alerts does — without deleting the shared doc.
  Future<void> markReadForKnowledgeReview({
    required String documentId,
    String? title,
  }) async {
    final docId = documentId.trim();
    if (docId.isEmpty) return;
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;
    try {
      final escalationSourceIds = <String>{};
      final escSnap = await _db
          .collection('escalations')
          .where('documentId', isEqualTo: docId)
          .limit(20)
          .get();
      for (final esc in escSnap.docs) {
        escalationSourceIds.add('esc_${esc.id}');
      }

      final notifSnap = await _db
          .collection('adminNotifications')
          .orderBy('createdAt', descending: true)
          .limit(40)
          .get();
      final notices = notifSnap.docs.map(
        (d) => MapEntry(d.id, d.data()),
      );
      final ids = adminKnowledgeReviewAlertIds(
        notices: notices,
        documentId: docId,
        title: title,
        escalationSourceIds: escalationSourceIds,
      );
      await markReadIds(ids);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('adminNotif markReadForKnowledgeReview failed: $e');
      }
      // Why: opening the review sheet must not fail if mark-read races offline.
    }
  }

  /// Hide this shared alert from this user's inbox (does not delete the doc).
  Future<void> dismiss(String id) async {
    final cleaned = id.trim();
    if (cleaned.isEmpty) return;
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;
    try {
      await _db.collection('users').doc(uid).set(
        {
          'adminNotifDismissedIds': FieldValue.arrayUnion([cleaned]),
          'adminNotifReadIds': FieldValue.arrayUnion([cleaned]),
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    } catch (e) {
      if (kDebugMode) debugPrint('adminNotif dismiss failed: $e');
      rethrow;
    }
  }

  Future<void> markAllRead() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;
    try {
      await _db.collection('users').doc(uid).set(
        {
          'adminNotifReadAt': FieldValue.serverTimestamp(),
          // Why: watermark covers the current window; drop per-id reads to
          // keep the user doc from growing forever.
          'adminNotifReadIds': <String>[],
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

  static Set<String> _idSetFromUser(Map<String, dynamic>? data, String key) {
    final raw = data?[key];
    if (raw is! List) return const {};
    return raw
        .map((e) => '$e'.trim())
        .where((e) => e.isNotEmpty)
        .toSet();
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
    this.documentId,
    this.priority,
    this.isUnread = true,
    this.isDismissed = false,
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

  /// Corpus / HITL document id when the writer set one (Knowledge reviews).
  final String? documentId;

  /// `high` / `normal` / `low` when the writer set severity (e.g. deletions).
  final String? priority;
  final bool isUnread;
  final bool isDismissed;

  factory AdminActivityNotice.fromDoc(
    QueryDocumentSnapshot<Map<String, dynamic>> doc, {
    DateTime? readAt,
    Set<String> readIds = const {},
    Set<String> dismissedIds = const {},
  }) {
    final data = doc.data();
    final created = data['createdAt'];
    final createdAt = created is Timestamp ? created.toDate() : null;
    final watermark = readAt ?? DateTime.fromMillisecondsSinceEpoch(0);
    final dismissed = dismissedIds.contains(doc.id);
    final markedRead = readIds.contains(doc.id);
    final afterWatermark = createdAt == null || createdAt.isAfter(watermark);
    final unread = !dismissed && !markedRead && afterWatermark;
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
    final documentIdRaw = '${data['documentId'] ?? ''}'.trim();
    return AdminActivityNotice(
      id: doc.id,
      type: type,
      category: category,
      title: '${data['title'] ?? 'Admin update'}',
      body: '${data['body'] ?? ''}',
      deepLink: '${data['deepLink'] ?? 'admin.dashboard'}',
      createdAt: createdAt,
      sourceId: data['sourceId']?.toString(),
      documentId: documentIdRaw.isEmpty ? null : documentIdRaw,
      priority: priority,
      isUnread: unread,
      isDismissed: dismissed,
    );
  }
}
