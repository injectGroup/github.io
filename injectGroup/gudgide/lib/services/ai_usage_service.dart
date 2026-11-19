import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:gudgide/core/user_profile.dart';

/// Display-side view of the AI allowance.
///
/// Why: the server (`functions/lib/aiQuota.js`) enforces the allowance; these
/// numbers only decide what the Plan screen shows, so keep them in step with
/// `AI_QUOTA` there.
abstract final class AiAllowance {
  static const starterCredits = 10;
  static const plusMonthlyMessages = 150;

  /// Credits the member can still spend, from the Functions-owned usage doc.
  /// A missing doc means nothing has been spent yet.
  static int creditsLeft(
    PlanTier tier,
    Map<String, dynamic>? usage, {
    required DateTime now,
  }) {
    if (tier == PlanTier.plus) {
      final thisMonth = '${now.toUtc().year}-'
          '${now.toUtc().month.toString().padLeft(2, '0')}';
      final used = usage?['monthKey'] == thisMonth
          ? (usage?['monthlyUsed'] as num?)?.toInt() ?? 0
          : 0;
      return (plusMonthlyMessages - used).clamp(0, plusMonthlyMessages);
    }
    final remaining = (usage?['starterCreditsRemaining'] as num?)?.toInt();
    return (remaining ?? starterCredits).clamp(0, starterCredits);
  }
}

/// Streams the member's own `users/{uid}/usage/ai` doc (read-only for clients).
class AiUsageService {
  AiUsageService({FirebaseFirestore? firestore, FirebaseAuth? auth})
      : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  /// Raw usage doc data, or null when nothing has been spent (or signed out).
  Stream<Map<String, dynamic>?> watchUsage() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return Stream.value(null);
    return _db
        .collection('users')
        .doc(uid)
        .collection('usage')
        .doc('ai')
        .snapshots()
        .map((snap) => snap.data());
  }
}
