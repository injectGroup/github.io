/// Pure reputation scoring + tier helpers for dual-axis gamification.
///
/// Why: peer votes and AI audits must never invent negative deltas — keep the
/// rules in one place so Flutter UI and (later) Cloud Functions stay aligned.
/// See docs/design/community-trust-gamification.md.
library;

/// Reputation contribution tier (utility unlocks).
enum ReputationTier {
  member,
  silver,
  gold,
  sovereign,
}

/// Badge axis — Journey milestones vs help-others reputation.
enum BadgeAxis {
  journey,
  reputation,
}

/// Catalog entry for a displayable badge.
class BadgeDefinition {
  const BadgeDefinition({
    required this.id,
    required this.label,
    required this.axis,
    this.description = '',
  });

  final String id;
  final String label;
  final BadgeAxis axis;
  final String description;
}

/// Public-safe nametag / Player Card snapshot stored on `users/{uid}.reputation`.
class ReputationSnapshot {
  const ReputationSnapshot({
    this.points = 0,
    this.trustScore = 50,
    this.tier = ReputationTier.member,
    this.helpfulCount = 0,
    this.aiVerifiedCount = 0,
    this.aiAuditedCount = 0,
    this.helpedMembersEstimate = 0,
    this.hoursSavedEstimate = 0,
    this.level = 1,
    this.topBadgeId,
  });

  final int points;
  final double trustScore;
  final ReputationTier tier;
  final int helpfulCount;
  final int aiVerifiedCount;
  final int aiAuditedCount;
  final int helpedMembersEstimate;
  final int hoursSavedEstimate;
  final int level;
  final String? topBadgeId;

  double get aiAccuracyPercent {
    if (aiAuditedCount <= 0) return 0;
    final pct = (aiVerifiedCount / aiAuditedCount) * 100;
    if (pct < 0) return 0;
    if (pct > 100) return 100;
    return pct;
  }

  Map<String, dynamic> toFirestore() => {
        'points': points,
        'trustScore': trustScore,
        'tier': tier.name,
        'helpfulCount': helpfulCount,
        'aiVerifiedCount': aiVerifiedCount,
        'aiAuditedCount': aiAuditedCount,
        'helpedMembersEstimate': helpedMembersEstimate,
        'hoursSavedEstimate': hoursSavedEstimate,
        'level': level,
        if (topBadgeId != null) 'topBadgeId': topBadgeId,
      };

  factory ReputationSnapshot.fromFirestore(Map<String, dynamic>? data) {
    if (data == null) return const ReputationSnapshot();
    return ReputationSnapshot(
      points: (data['points'] as num?)?.toInt() ?? 0,
      trustScore: (data['trustScore'] as num?)?.toDouble() ?? 50,
      tier: parseReputationTier(data['tier'] as String?),
      helpfulCount: (data['helpfulCount'] as num?)?.toInt() ?? 0,
      aiVerifiedCount: (data['aiVerifiedCount'] as num?)?.toInt() ?? 0,
      aiAuditedCount: (data['aiAuditedCount'] as num?)?.toInt() ?? 0,
      helpedMembersEstimate:
          (data['helpedMembersEstimate'] as num?)?.toInt() ?? 0,
      hoursSavedEstimate: (data['hoursSavedEstimate'] as num?)?.toInt() ?? 0,
      level: (data['level'] as num?)?.toInt() ?? 1,
      topBadgeId: data['topBadgeId'] as String?,
    );
  }

  ReputationSnapshot copyWith({
    int? points,
    double? trustScore,
    ReputationTier? tier,
    int? helpfulCount,
    int? aiVerifiedCount,
    int? aiAuditedCount,
    int? helpedMembersEstimate,
    int? hoursSavedEstimate,
    int? level,
    String? topBadgeId,
  }) {
    return ReputationSnapshot(
      points: points ?? this.points,
      trustScore: trustScore ?? this.trustScore,
      tier: tier ?? this.tier,
      helpfulCount: helpfulCount ?? this.helpfulCount,
      aiVerifiedCount: aiVerifiedCount ?? this.aiVerifiedCount,
      aiAuditedCount: aiAuditedCount ?? this.aiAuditedCount,
      helpedMembersEstimate:
          helpedMembersEstimate ?? this.helpedMembersEstimate,
      hoursSavedEstimate: hoursSavedEstimate ?? this.hoursSavedEstimate,
      level: level ?? this.level,
      topBadgeId: topBadgeId ?? this.topBadgeId,
    );
  }
}

/// MVP tier thresholds (tune after telemetry).
abstract final class ReputationThresholds {
  static const silver = 50;
  static const gold = 250;
  static const sovereign = 1000;

  static const peerReactionPoints = 1;
  static const aiAccuratePoints = 5;
  static const aiConflictPoints = 0;
}

ReputationTier parseReputationTier(String? name) {
  switch (name) {
    case 'silver':
      return ReputationTier.silver;
    case 'gold':
      return ReputationTier.gold;
    case 'sovereign':
      return ReputationTier.sovereign;
    default:
      return ReputationTier.member;
  }
}

String reputationTierLabel(ReputationTier tier) {
  switch (tier) {
    case ReputationTier.member:
      return 'Member';
    case ReputationTier.silver:
      return 'Silver Contributor';
    case ReputationTier.gold:
      return 'Gold Guide';
    case ReputationTier.sovereign:
      return 'Sovereign Advisor';
  }
}

ReputationTier tierForPoints(int points) {
  if (points >= ReputationThresholds.sovereign) return ReputationTier.sovereign;
  if (points >= ReputationThresholds.gold) return ReputationTier.gold;
  if (points >= ReputationThresholds.silver) return ReputationTier.silver;
  return ReputationTier.member;
}

/// Points still needed to reach the next tier (0 at Sovereign).
int pointsToNextTier(int points) {
  final tier = tierForPoints(points);
  switch (tier) {
    case ReputationTier.member:
      return ReputationThresholds.silver - points;
    case ReputationTier.silver:
      return ReputationThresholds.gold - points;
    case ReputationTier.gold:
      return ReputationThresholds.sovereign - points;
    case ReputationTier.sovereign:
      return 0;
  }
}

/// 0–1 progress within the current tier band (ring fill).
double progressInCurrentTier(int points) {
  final tier = tierForPoints(points);
  switch (tier) {
    case ReputationTier.member:
      return (points / ReputationThresholds.silver).clamp(0.0, 1.0);
    case ReputationTier.silver:
      final span =
          ReputationThresholds.gold - ReputationThresholds.silver;
      return ((points - ReputationThresholds.silver) / span).clamp(0.0, 1.0);
    case ReputationTier.gold:
      final span =
          ReputationThresholds.sovereign - ReputationThresholds.gold;
      return ((points - ReputationThresholds.gold) / span).clamp(0.0, 1.0);
    case ReputationTier.sovereign:
      return 1.0;
  }
}

/// Display level from points (simple curve — Level 1 at 0 pts).
int levelForPoints(int points) {
  if (points <= 0) return 1;
  return 1 + (points / 25).floor();
}

/// Monotonic trust score: starts at 50, rises with verified help, never below 50.
double trustScoreFor({
  required int helpfulCount,
  required int aiVerifiedCount,
}) {
  final raw = 50 + (helpfulCount * 0.35) + (aiVerifiedCount * 1.2);
  if (raw < 50) return 50;
  if (raw > 99.5) return 99.5;
  return double.parse(raw.toStringAsFixed(1));
}

/// Peer Helpful / Verified reaction — always +1, never negative.
int pointsForPeerReaction() => ReputationThresholds.peerReactionPoints;

/// AI audit outcome — accurate +5, conflict/outdated +0 (no penalty).
int pointsForAiAudit({required bool accurate}) =>
    accurate
        ? ReputationThresholds.aiAccuratePoints
        : ReputationThresholds.aiConflictPoints;

/// Apply a non-negative delta and recompute derived fields.
ReputationSnapshot applyReputationDelta(
  ReputationSnapshot current, {
  required int delta,
  bool peerHelpful = false,
  bool aiAccurate = false,
  bool aiAudited = false,
}) {
  final safeDelta = delta < 0 ? 0 : delta;
  final points = current.points + safeDelta;
  final helpful =
      current.helpfulCount + (peerHelpful ? 1 : 0);
  final aiVerified =
      current.aiVerifiedCount + (aiAccurate ? 1 : 0);
  final aiAuditedCount =
      current.aiAuditedCount + (aiAudited ? 1 : 0);
  final helped = current.helpedMembersEstimate +
      (peerHelpful || aiAccurate ? 1 : 0);
  // Why: rough ego metric — ~20 minutes saved per verified help.
  final hours = ((helped * 20) / 60).round();

  return current.copyWith(
    points: points,
    helpfulCount: helpful,
    aiVerifiedCount: aiVerified,
    aiAuditedCount: aiAuditedCount,
    helpedMembersEstimate: helped,
    hoursSavedEstimate: hours,
    tier: tierForPoints(points),
    level: levelForPoints(points),
    trustScore: trustScoreFor(
      helpfulCount: helpful,
      aiVerifiedCount: aiVerified,
    ),
  );
}

/// Resolve a Journey string badge into a definition (Axis A).
BadgeDefinition journeyBadgeDefinition(String raw) {
  final id = raw.trim();
  return BadgeDefinition(
    id: id,
    label: id,
    axis: BadgeAxis.journey,
    description: 'Journey milestone',
  );
}

/// Known Axis B reputation badges (awarded later by Functions).
const List<BadgeDefinition> reputationBadgeCatalog = [
  BadgeDefinition(
    id: 'housing_sage',
    label: 'Housing Sage',
    axis: BadgeAxis.reputation,
    description: 'Trusted housing guidance',
  ),
  BadgeDefinition(
    id: 'nmc_exam_guide',
    label: 'NMC Exam Guide',
    axis: BadgeAxis.reputation,
    description: 'Trusted NMC / exam guidance',
  ),
  BadgeDefinition(
    id: 'top_5_contributor',
    label: 'Top 5% Contributor',
    axis: BadgeAxis.reputation,
    description: 'Top percentile helper in corridor',
  ),
  BadgeDefinition(
    id: 'top_1_contributor',
    label: 'Top 1% Contributor',
    axis: BadgeAxis.reputation,
    description: 'Elite helper in corridor',
  ),
];

BadgeDefinition? reputationBadgeById(String id) {
  for (final b in reputationBadgeCatalog) {
    if (b.id == id) return b;
  }
  return null;
}

/// Build dual-axis list from Journey badge strings + optional reputation ids.
List<BadgeDefinition> dualAxisBadges({
  required Iterable<String> journeyBadges,
  Iterable<String> reputationBadgeIds = const [],
}) {
  final out = <BadgeDefinition>[];
  final seen = <String>{};
  for (final raw in journeyBadges) {
    final def = journeyBadgeDefinition(raw);
    if (seen.add(def.id)) out.add(def);
  }
  for (final id in reputationBadgeIds) {
    final def = reputationBadgeById(id) ??
        BadgeDefinition(
          id: id,
          label: id,
          axis: BadgeAxis.reputation,
        );
    if (seen.add(def.id)) out.add(def);
  }
  return out;
}
