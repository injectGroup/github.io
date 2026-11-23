import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:gudgide/core/ops_email_alert_prefs.dart';

/// Per-user ops email category prefs (`users/{uid}.opsEmailAlerts`).
///
/// Why: super admin always gets ops mail from Functions; staff only when a
/// category is explicitly enabled on their profile. Missing keys mean OFF.
class OpsEmailPrefsService {
  OpsEmailPrefsService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  DocumentReference<Map<String, dynamic>>? get _userRef {
    final uid = _auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) return null;
    return _db.collection('users').doc(uid);
  }

  Stream<Map<String, bool>> watchPrefs() {
    final ref = _userRef;
    if (ref == null) {
      return Stream.value(opsEmailPrefsWithDefaults(null));
    }
    return ref.snapshots().map((snap) {
      final raw = snap.data()?['opsEmailAlerts'];
      return opsEmailPrefsWithDefaults(
        raw is Map<String, dynamic> ? raw : null,
      );
    });
  }

  Future<Map<String, bool>> loadPrefs() async {
    try {
      final ref = _userRef;
      if (ref == null) return opsEmailPrefsWithDefaults(null);
      final snap = await ref.get();
      final raw = snap.data()?['opsEmailAlerts'];
      return opsEmailPrefsWithDefaults(
        raw is Map<String, dynamic> ? raw : null,
      );
    } catch (e) {
      if (kDebugMode) debugPrint('opsEmailPrefs load failed: $e');
      return opsEmailPrefsWithDefaults(null);
    }
  }

  Future<void> setCategory(String id, bool enabled) async {
    final key = id.trim();
    if (key.isEmpty) return;
    final ref = _userRef;
    if (ref == null) {
      throw StateError('Sign in required to update ops email preferences.');
    }
    await ref.set(
      {
        'opsEmailAlerts.$key': enabled,
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }
}
