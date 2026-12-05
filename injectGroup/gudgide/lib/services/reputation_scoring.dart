/// Pure reputation scoring + tier helpers for dual-axis gamification.
///
/// Why: peer votes and AI audits must never invent negative deltas — keep the
/// rules in one place so Flutter UI and (later) Cloud Functions stay aligned.
/// Only moderation strikes lower the Trust Score (see [trustScoreFor]).
/// See docs/design/community-trust-gamification.md.
library;

import 'package:gudgide/services/strike_policy.dart';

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

/// Shelf display category for Badges of honour collections.
///
/// Why: stage / lifetime / community medals share one dual-axis list but must
/// read as separate shelves so members can scan credibility vs help-others.
enum HonourBadgeCategory {
  stage,
  lifetime,
  community,
}

extension HonourBadgeCategoryLabel on HonourBadgeCategory {
  String get label {
    switch (this) {
      case HonourBadgeCategory.stage:
        return 'Stage medals';
      case HonourBadgeCategory.lifetime:
        return 'Lifetime Journey';
      case HonourBadgeCategory.community:
        return 'Community trust';
    }
  }
}

/// One non-empty shelf section for Progress Card / Journey Badges.
class HonourBadgeGroup {
  const HonourBadgeGroup({
    required this.category,
    required this.badges,
  });

  final HonourBadgeCategory category;
  final List<BadgeDefinition> badges;

  String get label => category.label;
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
    this.trustScore = 0,
    this.tier = ReputationTier.member,
    this.helpfulCount = 0,
    this.aiVerifiedCount = 0,
    this.aiAuditedCount = 0,
    this.helpedMembersEstimate = 0,
    this.hoursSavedEstimate = 0,
    this.level = 1,
    this.topBadgeId,
    this.strikes = 0,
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

  /// Moderation strikes on record (Functions-owned) — each lowers [trustScore].
  final int strikes;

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
        'strikes': strikes,
        if (topBadgeId != null) 'topBadgeId': topBadgeId,
      };

  factory ReputationSnapshot.fromFirestore(Map<String, dynamic>? data) {
    if (data == null) return const ReputationSnapshot();
    return ReputationSnapshot(
      points: (data['points'] as num?)?.toInt() ?? 0,
      trustScore: (data['trustScore'] as num?)?.toDouble() ?? 0,
      tier: parseReputationTier(data['tier'] as String?),
      helpfulCount: (data['helpfulCount'] as num?)?.toInt() ?? 0,
      aiVerifiedCount: (data['aiVerifiedCount'] as num?)?.toInt() ?? 0,
      aiAuditedCount: (data['aiAuditedCount'] as num?)?.toInt() ?? 0,
      helpedMembersEstimate:
          (data['helpedMembersEstimate'] as num?)?.toInt() ?? 0,
      hoursSavedEstimate: (data['hoursSavedEstimate'] as num?)?.toInt() ?? 0,
      level: (data['level'] as num?)?.toInt() ?? 1,
      topBadgeId: data['topBadgeId'] as String?,
      strikes: (data['strikes'] as num?)?.toInt() ?? 0,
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
    int? strikes,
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
      strikes: strikes ?? this.strikes,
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

/// Minimum peer helpfuls before Trust shows a number (else "Building").
const int kTrustHelpfulEvidenceThreshold = 5;

/// Minimum AI-verified answers before Trust shows a number (else "Building").
const int kTrustAiEvidenceThreshold = 2;

/// Hard cap for earned Community Trust (never 100 — humility for advice).
const double kTrustScoreCap = 99.0;

/// Whether the member has enough verified help to show a numeric Trust %.
bool trustEvidenceReady({
  required int helpfulCount,
  required int aiVerifiedCount,
}) {
  return helpfulCount >= kTrustHelpfulEvidenceThreshold ||
      aiVerifiedCount >= kTrustAiEvidenceThreshold;
}

/// Slow earned trust from peer + AI help — starts near 0, not 50.
///
/// Why: a blank-slate helper must not look halfway trusted. Diminishing peer
/// returns blunt vote-farming; AI accuracy is stronger but soft-capped.
double trustScoreFor({
  required int helpfulCount,
  required int aiVerifiedCount,
  int strikes = 0,
}) {
  final peer = _peerTrustPoints(helpfulCount);
  // Soft-cap AI contribution (~40 pts at high volume).
  final ai = (aiVerifiedCount * 2.0).clamp(0.0, 40.0);
  var earned = peer + ai;
  if (earned > kTrustScoreCap) earned = kTrustScoreCap;
  if (earned < 0) earned = 0;
  if (strikes <= 0) return double.parse(earned.toStringAsFixed(1));
  final struck = earned - (strikes * kTrustPenaltyPerStrike);
  final bounded = struck < kTrustScoreFloor ? kTrustScoreFloor : struck;
  return double.parse(bounded.toStringAsFixed(1));
}

double _peerTrustPoints(int helpfulCount) {
  if (helpfulCount <= 0) return 0;
  var total = 0.0;
  for (var i = 1; i <= helpfulCount; i++) {
    if (i <= 10) {
      total += 0.3;
    } else if (i <= 50) {
      total += 0.15;
    } else {
      total += 0.05;
    }
  }
  return total;
}

/// UI label: "Building" until evidence, else "N" or "N.N".
String formatTrustDisplay({
  required double trustScore,
  required int helpfulCount,
  required int aiVerifiedCount,
}) {
  if (!trustEvidenceReady(
    helpfulCount: helpfulCount,
    aiVerifiedCount: aiVerifiedCount,
  )) {
    return 'Building';
  }
  if (trustScore == trustScore.roundToDouble()) {
    return trustScore.round().toString();
  }
  return trustScore.toStringAsFixed(1);
}

/// Whether [formatTrustDisplay] returned the Building label (not a number).
bool trustDisplayIsBuilding(String display) => display == 'Building';

/// Community Trust UI: "Building" or "N%" / "N.N%" (same rule as Player Card).
///
/// Why: Settings and Profile must not show a raw trustScore before evidence —
/// that looks like a fake floor and breaks GDS-001.
String communityTrustPercentLabel({
  required double trustScore,
  required int helpfulCount,
  required int aiVerifiedCount,
}) {
  final raw = formatTrustDisplay(
    trustScore: trustScore,
    helpfulCount: helpfulCount,
    aiVerifiedCount: aiVerifiedCount,
  );
  return trustDisplayIsBuilding(raw) ? 'Building' : '$raw%';
}

/// Silver+ custom profile accents (Player Card unlock).
const Set<String> kProfileAccentIds = {
  'standard',
  'goldWash',
  'sage',
};

/// Silver Contributor and above may pick a non-standard [profileAccent].
bool reputationTierAllowsProfileAccent(ReputationTier tier) =>
    tier != ReputationTier.member;

/// Sovereign Advisor may advertise a mentorship listing (payments deferred).
bool reputationTierAllowsMentorshipListing(ReputationTier tier) =>
    tier == ReputationTier.sovereign;

/// Clamp accent to standard when Member or when the id is unknown.
String normalizeProfileAccent({
  required ReputationTier tier,
  required String accent,
}) {
  if (!reputationTierAllowsProfileAccent(tier)) return 'standard';
  final id = accent.trim();
  if (id.isEmpty || !kProfileAccentIds.contains(id)) return 'standard';
  return id;
}

/// Mentorship listing only sticks for Sovereign; otherwise force off.
bool normalizeMentorshipListingActive({
  required ReputationTier tier,
  required bool active,
}) {
  if (!reputationTierAllowsMentorshipListing(tier)) return false;
  return active;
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
      strikes: current.strikes,
    ),
  );
}

/// Lifetime Journey medals always eligible for the Progress Card shelf.
const Set<String> kLifetimeJourneyShelfMedals = {
  'Trailblazer',
  'Visa Veteran',
  'First 90 Days',
  '1 Year on Journey',
};

final RegExp _stageCompleteMedal = RegExp(r'^Stage \d+ complete$');

/// Progress Card / Journey shelf: stage medals + lifetime only (not task stickers).
bool isJourneyShelfMedal(String raw) {
  final id = raw.trim();
  if (id.isEmpty) return false;
  if (kLifetimeJourneyShelfMedals.contains(id)) return true;
  return _stageCompleteMedal.hasMatch(id);
}

/// Stage medal label awarded on stage complete (must match JourneyService).
String stageCompleteMedalLabel(int stageNumber) =>
    'Stage $stageNumber complete';

/// Resolve a Journey string badge into a definition (Axis A).
BadgeDefinition journeyBadgeDefinition(String raw) {
  final id = raw.trim();
  final shelf = isJourneyShelfMedal(id);
  return BadgeDefinition(
    id: id,
    label: id,
    axis: BadgeAxis.journey,
    description: shelf ? 'Journey medal' : 'Journey task checkpoint',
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
///
/// When [shelfOnly] is true, task-level Journey `badgeOnVerify` labels are
/// omitted so Progress Card shows medals, not a receipt log.
List<BadgeDefinition> dualAxisBadges({
  required Iterable<String> journeyBadges,
  Iterable<String> reputationBadgeIds = const [],
  bool shelfOnly = true,
}) {
  final out = <BadgeDefinition>[];
  final seen = <String>{};
  for (final raw in journeyBadges) {
    if (shelfOnly && !isJourneyShelfMedal(raw)) continue;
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

/// Resolve which honour shelf section a badge belongs in.
HonourBadgeCategory honourBadgeCategory(BadgeDefinition badge) {
  if (badge.axis == BadgeAxis.reputation) {
    return HonourBadgeCategory.community;
  }
  final id = badge.id.trim();
  if (_stageCompleteMedal.hasMatch(id)) {
    return HonourBadgeCategory.stage;
  }
  return HonourBadgeCategory.lifetime;
}

int _stageMedalSortKey(String id) {
  final match = _stageCompleteCapture.firstMatch(id.trim());
  if (match == null) return 999;
  return int.tryParse(match.group(1) ?? '') ?? 999;
}

int _lifetimeMedalSortKey(String id) {
  final idx = kLifetimeJourneyShelfMedals.toList().indexOf(id.trim());
  return idx < 0 ? 999 : idx;
}

int _communityMedalSortKey(String id) {
  final idx = reputationBadgeCatalog.indexWhere((b) => b.id == id.trim());
  return idx < 0 ? 999 : idx;
}

/// Group dual-axis shelf medals into Stage / Lifetime / Community sections.
///
/// Empty categories are omitted. Order inside each section is stable and
/// product-canonical (stage number, lifetime registry, reputation catalog).
List<HonourBadgeGroup> groupHonourBadges(Iterable<BadgeDefinition> badges) {
  final stage = <BadgeDefinition>[];
  final lifetime = <BadgeDefinition>[];
  final community = <BadgeDefinition>[];

  for (final badge in badges) {
    switch (honourBadgeCategory(badge)) {
      case HonourBadgeCategory.stage:
        stage.add(badge);
      case HonourBadgeCategory.lifetime:
        lifetime.add(badge);
      case HonourBadgeCategory.community:
        community.add(badge);
    }
  }

  stage.sort(
    (a, b) => _stageMedalSortKey(a.id).compareTo(_stageMedalSortKey(b.id)),
  );
  lifetime.sort(
    (a, b) =>
        _lifetimeMedalSortKey(a.id).compareTo(_lifetimeMedalSortKey(b.id)),
  );
  community.sort(
    (a, b) =>
        _communityMedalSortKey(a.id).compareTo(_communityMedalSortKey(b.id)),
  );

  return [
    if (stage.isNotEmpty)
      HonourBadgeGroup(category: HonourBadgeCategory.stage, badges: stage),
    if (lifetime.isNotEmpty)
      HonourBadgeGroup(
        category: HonourBadgeCategory.lifetime,
        badges: lifetime,
      ),
    if (community.isNotEmpty)
      HonourBadgeGroup(
        category: HonourBadgeCategory.community,
        badges: community,
      ),
  ];
}

/// Journey medals for Progress Card / Journey Badges section.
List<String> shelfJourneyBadgeLabels(Iterable<String> journeyBadges) {
  final out = <String>[];
  final seen = <String>{};
  for (final raw in journeyBadges) {
    final id = raw.trim();
    if (!isJourneyShelfMedal(id)) continue;
    if (seen.add(id)) out.add(id);
  }
  return out;
}

/// Max honour medals published on the public card (stage + lifetime + rep).
const int kMaxHonourBadges = 24;

/// Full Badges of honour id list (Journey shelf + reputation).
List<String> honourBadgeIds({
  required Iterable<String> journeyBadges,
  Iterable<String> reputationBadgeIds = const [],
}) {
  final out = <String>[];
  final seen = <String>{};
  for (final id in shelfJourneyBadgeLabels(journeyBadges)) {
    if (seen.add(id)) out.add(id);
    if (out.length >= kMaxHonourBadges) return out;
  }
  for (final raw in reputationBadgeIds) {
    final id = raw.trim();
    if (id.isEmpty || !seen.add(id)) continue;
    out.add(id);
    if (out.length >= kMaxHonourBadges) break;
  }
  return out;
}

/// Face mark drawn on the 3D medal (number or short glyph).
class HonourBadgeFace {
  const HonourBadgeFace({
    required this.mark,
    required this.semanticLabel,
  });

  final String mark;
  final String semanticLabel;
}

final RegExp _stageCompleteCapture = RegExp(r'^Stage (\d+) complete$');

/// Resolve the mark shown inside the medal for [badgeId].
HonourBadgeFace honourBadgeFace(String badgeId) {
  final id = badgeId.trim();
  final stage = _stageCompleteCapture.firstMatch(id);
  if (stage != null) {
    final n = stage.group(1)!;
    return HonourBadgeFace(
      mark: n,
      semanticLabel: 'Stage $n complete',
    );
  }
  switch (id) {
    case 'Trailblazer':
      return const HonourBadgeFace(
        mark: 'TB',
        semanticLabel: 'Trailblazer',
      );
    case 'Visa Veteran':
      return const HonourBadgeFace(
        mark: 'VV',
        semanticLabel: 'Visa Veteran',
      );
    case 'First 90 Days':
      return const HonourBadgeFace(
        mark: '90',
        semanticLabel: 'First 90 Days',
      );
    case '1 Year on Journey':
      return const HonourBadgeFace(
        mark: '1Y',
        semanticLabel: '1 Year on Journey',
      );
    case 'housing_sage':
      return const HonourBadgeFace(
        mark: 'HS',
        semanticLabel: 'Housing Sage',
      );
    case 'nmc_exam_guide':
      return const HonourBadgeFace(
        mark: 'NMC',
        semanticLabel: 'NMC Exam Guide',
      );
    case 'top_5_contributor':
      return const HonourBadgeFace(
        mark: '5%',
        semanticLabel: 'Top 5% Contributor',
      );
    case 'top_1_contributor':
      return const HonourBadgeFace(
        mark: '1%',
        semanticLabel: 'Top 1% Contributor',
      );
    default:
      final compact = id.replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
      final mark = compact.length <= 3
          ? (compact.isEmpty ? '★' : compact.toUpperCase())
          : compact.substring(0, 2).toUpperCase();
      return HonourBadgeFace(mark: mark, semanticLabel: id);
  }
}
