import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:gudgide/core/ops_email_alert_prefs.dart';

/// Shared ops-inbox email prefs (`config/opsEmailAlerts`).
///
/// Why: team@gudgide.com is one mailbox — toggles are org-wide, edited from
/// Staff profile. Missing fields stay ON.
class OpsEmailPrefsService {
  OpsEmailPrefsService({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> get _ref =>
      _db.collection('config').doc('opsEmailAlerts');

  Stream<Map<String, bool>> watchPrefs() {
    return _ref.snapshots().map((snap) {
      return opsEmailPrefsWithDefaults(snap.data());
    });
  }

  Future<Map<String, bool>> loadPrefs() async {
    try {
      final snap = await _ref.get();
      return opsEmailPrefsWithDefaults(snap.data());
    } catch (e) {
      if (kDebugMode) debugPrint('opsEmailPrefs load failed: $e');
      return opsEmailPrefsWithDefaults(null);
    }
  }

  Future<void> setCategory(String id, bool enabled) async {
    final key = id.trim();
    if (key.isEmpty) return;
    await _ref.set(
      {
        key: enabled,
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }
}
