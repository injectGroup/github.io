import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:gudgide/core/user_profile.dart';

/// Display-side view of the AI allowance.
///
/// Why: the server (`functions/lib/aiQuota.js`) enforces the allowance; these
/// numbers only decide what Plan / chat / Journey show, so keep them in step
/// with `AI_QUOTA` there.
abstract final class AiAllowance {
  static const starterCredits = 10;
  static const plusMonthlyMessages = 150;

  /// Soft warn when Free remaining credits are at or below this.
  static const freeWarnAtOrBelow = 2;

  /// Soft warn when Plus remaining messages are at or below this (~10%).
  static const plusWarnAtOrBelow = 15;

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

  /// How urgently the UI should surface remaining allowance near the composer.
  static AiAllowanceNoticeLevel noticeLevel(
    PlanTier tier,
    Map<String, dynamic>? usage, {
    required DateTime now,
  }) {
    final left = creditsLeft(tier, usage, now: now);
    if (left <= 0) return AiAllowanceNoticeLevel.exhausted;
    final warnAt =
        tier == PlanTier.plus ? plusWarnAtOrBelow : freeWarnAtOrBelow;
    if (left <= warnAt) return AiAllowanceNoticeLevel.nearExhausted;
    return AiAllowanceNoticeLevel.none;
  }

  /// Short composer / banner copy, or null when no notice is needed.
  ///
  /// Why: keep wording central so Lounge and Journey stay consistent and do
  /// not invent a second metering story beside Plan.
  static String? noticeMessage(
    PlanTier tier,
    Map<String, dynamic>? usage, {
    required DateTime now,
  }) {
    final level = noticeLevel(tier, usage, now: now);
    final left = creditsLeft(tier, usage, now: now);
    switch (level) {
      case AiAllowanceNoticeLevel.none:
        return null;
      case AiAllowanceNoticeLevel.nearExhausted:
        if (left == 1) {
          return 'Heads-up — 1 AI message left 💬 See Plan if you need more.';
        }
        return 'Heads-up — $left AI messages left 💬 See Plan if you need more.';
      case AiAllowanceNoticeLevel.exhausted:
        if (tier == PlanTier.plus) {
          return "Oops — this month's AI allowance is used up 🗓️ "
              'See Plan for details.';
        }
        return "Oops — you're out of starter AI messages 💬 "
            'Community chat still works. See Plan for Plus.';
    }
  }

  /// Fallback chat bubble when the client already knows allowance is zero.
  ///
  /// Why: must sound like the guide talking — never spend a Vertex turn just
  /// to say the allowance is empty (keep in step with `quotaMessage` in
  /// `functions/lib/aiQuota.js`).
  static String exhaustedGuideCopy(PlanTier tier) {
    if (tier == PlanTier.plus) {
      return "Oops — you've hit this month's AI allowance 🗓️ It resets at "
          'the start of next month. In the meantime, Plan has the details if '
          'you want to review your membership.';
    }
    return "Oops — looks like you've used up your starter AI messages 💬 "
        'You can keep chatting with the community here. When you\'re ready '
        'for more guide help (and Journey chat rooms), pop over to Plan and '
        'check out gudgide Plus.';
  }
}

/// Composer / chat notice urgency for AI allowance.
enum AiAllowanceNoticeLevel {
  none,
  nearExhausted,
  exhausted,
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
