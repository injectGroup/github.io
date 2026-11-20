import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/ai_consent.dart';

/// A member's saved AI consent decision.
///
/// [synced] is false until the decision is written to `users/{uid}.aiConsent`,
/// so a decision made before sign-up reaches the account afterwards.
class AiConsentRecord {
  const AiConsentRecord({
    required this.granted,
    required this.version,
    required this.decidedAt,
    this.synced = false,
  });

  final bool granted;
  final String version;
  final DateTime decidedAt;
  final bool synced;

  AiConsentStatus get status =>
      granted ? AiConsentStatus.granted : AiConsentStatus.declined;

  AiConsentRecord markSynced() => AiConsentRecord(
        granted: granted,
        version: version,
        decidedAt: decidedAt,
        synced: true,
      );

  Map<String, Object?> toJson() => {
        'granted': granted,
        'version': version,
        'decidedAt': decidedAt.toUtc().toIso8601String(),
        'synced': synced,
      };

  /// Null when the stored value is malformed. A malformed record counts as no
  /// decision, so the member is asked again instead of guessed at.
  static AiConsentRecord? fromJson(Map<String, dynamic> json) {
    final granted = json['granted'];
    final version = json['version'];
    final decidedAt = DateTime.tryParse(json['decidedAt']?.toString() ?? '');
    if (granted is! bool || version is! String || decidedAt == null) {
      return null;
    }
    return AiConsentRecord(
      granted: granted,
      version: version,
      decidedAt: decidedAt,
      synced: json['synced'] == true,
    );
  }
}

/// Device copy of the consent decision, read before every AI call.
///
/// Only the current [aiConsentVersion] counts. An older decision is ignored, so
/// a changed notice asks the member again.
///
/// Why: device storage can be unavailable (for example an iOS build whose
/// native plugin is not linked yet: `PlatformException(channel-error)`). That
/// must not break every onboarding turn, so storage errors are logged and the
/// decision is held in memory for this app session instead.
class AiConsentStore {
  AiConsentStore({Future<SharedPreferences> Function()? preferencesLoader})
      : _preferencesLoader = preferencesLoader ?? SharedPreferences.getInstance;

  static const _key = 'ai_consent_record_v1';

  final Future<SharedPreferences> Function() _preferencesLoader;

  /// Set only while the device copy could not be written or removed.
  ///
  /// Why: static, because Settings, chat and onboarding each create their own
  /// store object. A per-object fallback is lost as soon as Settings closes, so
  /// the switch would show "off" again after a decision made this session.
  static AiConsentRecord? _sessionRecord;

  /// Null when there is no decision for the current version.
  Future<AiConsentRecord?> load() async {
    try {
      final prefs = await _preferencesLoader();
      final raw = prefs.getString(_key);
      if (raw == null) return null;
      final record = _decode(raw);
      if (record == null || record.version != aiConsentVersion) return null;
      return record;
    } catch (e) {
      debugPrint('ai_consent_store_load_failed: $e');
      return _sessionRecord;
    }
  }

  Future<void> save(AiConsentRecord record) async {
    try {
      final prefs = await _preferencesLoader();
      await prefs.setString(_key, jsonEncode(record.toJson()));
      _sessionRecord = null;
    } catch (e) {
      debugPrint('ai_consent_store_save_failed: $e');
      _sessionRecord = record;
    }
  }

  Future<void> clear() async {
    _sessionRecord = null;
    try {
      final prefs = await _preferencesLoader();
      await prefs.remove(_key);
    } catch (e) {
      debugPrint('ai_consent_store_clear_failed: $e');
    }
  }

  static AiConsentRecord? _decode(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      return AiConsentRecord.fromJson(decoded);
    } on FormatException catch (e) {
      // Why: corrupt storage must not block the guide; the member is re-asked.
      debugPrint('ai_consent_store: unreadable record ($e)');
      return null;
    }
  }
}

/// Copy of the decision on `users/{uid}`, which the server reads.
///
/// Why: `ragChat` refuses AI calls for signed-in members unless this document
/// says consent was given for the current version.
class AiConsentProfileStore {
  AiConsentProfileStore({FirebaseFirestore? firestore})
      : _firestoreOverride = firestore;

  final FirebaseFirestore? _firestoreOverride;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  /// Returns the stored decision for the current version, or null.
  Future<AiConsentRecord?> read(String uid) async {
    final snap = await _firestore.collection('users').doc(uid).get();
    final raw = snap.data()?['aiConsent'];
    if (raw is! Map) return null;
    final record = AiConsentRecord.fromJson(Map<String, dynamic>.from(raw));
    if (record == null || record.version != aiConsentVersion) return null;
    return record.markSynced();
  }

  /// Writes the decision. Throws on failure; callers decide whether to retry.
  Future<void> write(String uid, AiConsentRecord record) async {
    await _firestore.collection('users').doc(uid).set(
      {
        'aiConsent': {
          'granted': record.granted,
          'version': record.version,
          'decidedAt': record.decidedAt.toUtc().toIso8601String(),
        },
      },
      SetOptions(merge: true),
    );
  }
}
