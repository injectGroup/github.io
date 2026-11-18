/// Three-strike community moderation policy — pure rules + server result model.
///
/// Why: strikes are owned by Cloud Functions (`functions/lib/strikes.js`) so a
/// member cannot clear them by restarting the app. This file holds the numbers
/// the UI and Trust Score maths must agree on. See
/// docs/design/moderation-strikes.md.
library;

/// Strikes that trigger a ban from community chat.
const int kMaxStrikes = 3;

/// Trust Score points removed per strike (mirrors `functions/lib/reputation.js`).
const double kTrustPenaltyPerStrike = 10;

/// A struck member's Trust Score never shows below this.
const double kTrustScoreFloor = 10;

/// What the member sees when chat is closed to them (strike 3).
const String kBannedChatNotice =
    'Your community chat access has been removed after 3 strikes. '
    'Email support@gudgide.com if you would like the team to review it.';

/// Where a member sits in the process after a strike is recorded.
enum StrikeStage {
  /// Strike 1 — warning only.
  warning,

  /// Strike 2 — final warning; staff are told.
  finalWarning,

  /// Strike 3 — chat access removed; staff are told.
  banned,
}

StrikeStage strikeStageFor(int strikeCount) {
  if (strikeCount >= kMaxStrikes) return StrikeStage.banned;
  if (strikeCount == kMaxStrikes - 1) return StrikeStage.finalWarning;
  return StrikeStage.warning;
}

/// Outcome returned by the `moderateMessage` callable for a flagged message.
class StrikeResult {
  const StrikeResult({
    required this.counted,
    required this.strikeCount,
    required this.banned,
    required this.trustScore,
    required this.notice,
    this.reason = 'contact_exfiltration',
  });

  /// False when the server did not add a strike (already banned, or a repeat
  /// inside the cooldown window — see `STRIKE_COOLDOWN_MS` on the server).
  final bool counted;
  final int strikeCount;
  final bool banned;
  final double trustScore;
  final String notice;
  final String reason;

  StrikeStage get stage => strikeStageFor(strikeCount);

  factory StrikeResult.fromMap(Map<String, dynamic> data) {
    return StrikeResult(
      counted: data['counted'] == true,
      strikeCount: (data['strikeCount'] as num?)?.toInt() ?? 0,
      banned: data['banned'] == true,
      trustScore: (data['trustScore'] as num?)?.toDouble() ?? 50,
      notice: (data['notice'] as String?) ?? '',
      reason: (data['reason'] as String?) ?? 'contact_exfiltration',
    );
  }
}
