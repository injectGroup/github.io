import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:gudgide/core/public_profile.dart';

/// Reads another member's public card, `publicProfiles/{uid}`.
///
/// Why a short cache: a chat shows the same few authors again and again, and a
/// card reopened a moment later should not cost another read. Reputation moves
/// slowly, so a few minutes of staleness is fine.
class PublicProfileService {
  /// [readDoc] and [now] are seams for tests; production reads Firestore.
  PublicProfileService({
    Future<Map<String, dynamic>?> Function(String uid)? readDoc,
    DateTime Function()? now,
  }) : _readDoc = readDoc ?? _readFromFirestore,
       _now = now ?? DateTime.now;

  static const cacheTtl = Duration(minutes: 5);

  final Future<Map<String, dynamic>?> Function(String uid) _readDoc;
  final DateTime Function() _now;
  final Map<String, ({DateTime at, PublicProfile? profile})> _cache = {};

  /// Epochs so Profile refresh / photo upload can bust Chat's instance cache
  /// without sharing the whole map (tests keep isolated caches).
  static int _globalEpoch = 0;
  static final Map<String, int> _uidEpoch = {};
  int _seenGlobalEpoch = 0;
  final Map<String, int> _seenUidEpoch = {};

  static Future<Map<String, dynamic>?> _readFromFirestore(String uid) async {
    final snap = await FirebaseFirestore.instance
        .collection('publicProfiles')
        .doc(uid)
        .get();
    return snap.data();
  }

  /// Marks cards stale so the next [fetch] hits Firestore.
  ///
  /// Pass [uid] to bust one member; omit to bust everyone.
  static void invalidate([String? uid]) {
    if (uid == null || uid.isEmpty) {
      _globalEpoch++;
      return;
    }
    _uidEpoch[uid] = (_uidEpoch[uid] ?? 0) + 1;
  }

  void _applyInvalidations(String uid) {
    if (_seenGlobalEpoch != _globalEpoch) {
      _cache.clear();
      _seenUidEpoch.clear();
      _seenGlobalEpoch = _globalEpoch;
    }
    final want = _uidEpoch[uid] ?? 0;
    if ((_seenUidEpoch[uid] ?? 0) != want) {
      _cache.remove(uid);
      _seenUidEpoch[uid] = want;
    }
  }

  /// The member's public card, or null when none exists or it cannot be read.
  ///
  /// A failure is not cached, and the card falls back to the message nametag,
  /// so a flaky network or a missing card never blocks the viewer.
  Future<PublicProfile?> fetch(String uid) async {
    _applyInvalidations(uid);
    final cached = _cache[uid];
    if (cached != null && _now().difference(cached.at) < cacheTtl) {
      return cached.profile;
    }
    try {
      final profile = PublicProfile.fromFirestore(await _readDoc(uid));
      _cache[uid] = (at: _now(), profile: profile);
      return profile;
    } on FirebaseException catch (e) {
      debugPrint('public_profile_read_failed code=${e.code} uid=$uid');
      return null;
    }
  }
}
