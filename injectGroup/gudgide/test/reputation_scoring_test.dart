import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/services/reputation_scoring.dart';
import 'package:gudgide/services/strike_policy.dart';

void main() {
  test('peer reaction awards +1 and never negative', () {
    expect(pointsForPeerReaction(), 1);
    final next = applyReputationDelta(
      const ReputationSnapshot(),
      delta: pointsForPeerReaction(),
      peerHelpful: true,
    );
    expect(next.points, 1);
    expect(next.helpfulCount, 1);
    expect(next.tier, ReputationTier.member);
  });

  test('AI accurate +5, conflict +0 (no penalty)', () {
    expect(pointsForAiAudit(accurate: true), 5);
    expect(pointsForAiAudit(accurate: false), 0);

    final base = const ReputationSnapshot(points: 10);
    final good = applyReputationDelta(
      base,
      delta: pointsForAiAudit(accurate: true),
      aiAccurate: true,
      aiAudited: true,
    );
    expect(good.points, 15);
    expect(good.aiVerifiedCount, 1);

    final bad = applyReputationDelta(
      good,
      delta: pointsForAiAudit(accurate: false),
      aiAudited: true,
    );
    expect(bad.points, 15);
    expect(bad.aiAuditedCount, 2);
    expect(bad.aiAccuracyPercent, closeTo(50, 0.01));
  });

  test('negative delta is clamped to zero', () {
    final next = applyReputationDelta(
      const ReputationSnapshot(points: 40),
      delta: -99,
    );
    expect(next.points, 40);
  });

  test('tier thresholds Silver 50 / Gold 250 / Sovereign 1000', () {
    expect(tierForPoints(0), ReputationTier.member);
    expect(tierForPoints(49), ReputationTier.member);
    expect(tierForPoints(50), ReputationTier.silver);
    expect(tierForPoints(249), ReputationTier.silver);
    expect(tierForPoints(250), ReputationTier.gold);
    expect(tierForPoints(999), ReputationTier.gold);
    expect(tierForPoints(1000), ReputationTier.sovereign);
  });

  test('progress ring and points-to-next are coherent', () {
    expect(pointsToNextTier(0), 50);
    expect(progressInCurrentTier(25), closeTo(0.5, 0.001));
    expect(pointsToNextTier(1000), 0);
    expect(progressInCurrentTier(1000), 1.0);
  });

  test('trust starts near zero and rises slowly; capped at 99', () {
    final low = trustScoreFor(helpfulCount: 0, aiVerifiedCount: 0);
    final mid = trustScoreFor(helpfulCount: 5, aiVerifiedCount: 0);
    final high = trustScoreFor(helpfulCount: 200, aiVerifiedCount: 80);
    expect(low, 0);
    expect(mid, closeTo(1.5, 0.01));
    expect(high, lessThanOrEqualTo(kTrustScoreCap));
    expect(high, greaterThan(mid));
  });

  test('Building until helpful or AI evidence threshold', () {
    expect(
      trustEvidenceReady(helpfulCount: 4, aiVerifiedCount: 1),
      isFalse,
    );
    expect(
      trustEvidenceReady(helpfulCount: 5, aiVerifiedCount: 0),
      isTrue,
    );
    expect(
      trustEvidenceReady(helpfulCount: 0, aiVerifiedCount: 2),
      isTrue,
    );
    expect(
      formatTrustDisplay(
        trustScore: 1.5,
        helpfulCount: 4,
        aiVerifiedCount: 0,
      ),
      'Building',
    );
    expect(
      formatTrustDisplay(
        trustScore: 1.5,
        helpfulCount: 5,
        aiVerifiedCount: 0,
      ),
      '1.5',
    );
  });

  test('each strike takes 10 off the trust score, never below the floor', () {
    expect(trustScoreFor(helpfulCount: 0, aiVerifiedCount: 0, strikes: 1), 10);
    expect(
      trustScoreFor(helpfulCount: 0, aiVerifiedCount: 0, strikes: 3),
      kTrustScoreFloor,
    );
    expect(
      trustScoreFor(helpfulCount: 0, aiVerifiedCount: 0, strikes: 9),
      kTrustScoreFloor,
    );
    final struckHigh = trustScoreFor(
      helpfulCount: 500,
      aiVerifiedCount: 500,
      strikes: 1,
    );
    // Peer diminishing + AI soft-cap (~71.5) minus one strike.
    expect(struckHigh, closeTo(61.5, 0.1));
  });

  test('later help keeps the strike penalty on the score', () {
    final struck = const ReputationSnapshot(strikes: 2, trustScore: 0);
    final helped = applyReputationDelta(
      struck,
      delta: pointsForPeerReaction(),
      peerHelpful: true,
    );
    expect(helped.strikes, 2);
    // 0.3 peer − 20 strike → floor 10
    expect(helped.trustScore, kTrustScoreFloor);
  });

  test('dual-axis badges keep Journey separate from Reputation catalog', () {
    final badges = dualAxisBadges(
      journeyBadges: ['Visa Veteran', 'Trailblazer'],
      reputationBadgeIds: ['housing_sage'],
    );
    expect(badges.length, 3);
    expect(badges.where((b) => b.axis == BadgeAxis.journey).length, 2);
    expect(badges.where((b) => b.axis == BadgeAxis.reputation).length, 1);
    expect(badges.last.label, 'Housing Sage');
  });

  test('groupHonourBadges sorts into Stage / Lifetime / Community', () {
    final badges = dualAxisBadges(
      journeyBadges: [
        'Visa Veteran',
        'Stage 3 complete',
        'Trailblazer',
        'Stage 1 complete',
      ],
      reputationBadgeIds: ['nmc_exam_guide', 'housing_sage'],
    );
    final groups = groupHonourBadges(badges);
    expect(groups.map((g) => g.category).toList(), [
      HonourBadgeCategory.stage,
      HonourBadgeCategory.lifetime,
      HonourBadgeCategory.community,
    ]);
    expect(groups[0].badges.map((b) => b.id).toList(), [
      'Stage 1 complete',
      'Stage 3 complete',
    ]);
    expect(groups[1].badges.map((b) => b.id).toList(), [
      'Trailblazer',
      'Visa Veteran',
    ]);
    expect(groups[2].badges.map((b) => b.id).toList(), [
      'housing_sage',
      'nmc_exam_guide',
    ]);
    expect(groups.every((g) => g.badges.isNotEmpty), isTrue);
  });

  test('groupHonourBadges omits empty categories', () {
    final groups = groupHonourBadges([
      journeyBadgeDefinition('Stage 2 complete'),
    ]);
    expect(groups.length, 1);
    expect(groups.single.category, HonourBadgeCategory.stage);
    expect(groups.single.label, 'Stage medals');
  });

  test('honour badge faces use numbers and short marks', () {
    expect(honourBadgeFace('Stage 3 complete').mark, '3');
    expect(honourBadgeFace('Stage 3 complete').semanticLabel, 'Stage 3 complete');
    expect(honourBadgeFace('Trailblazer').mark, 'TB');
    expect(honourBadgeFace('Visa Veteran').mark, 'VV');
    expect(honourBadgeFace('housing_sage').mark, 'HS');
  });

  test('shelf filter keeps stage medals and drops task stickers', () {
    expect(isJourneyShelfMedal('Stage 3 complete'), isTrue);
    expect(isJourneyShelfMedal('Trailblazer'), isTrue);
    expect(isJourneyShelfMedal('Wealth basics'), isFalse);
    expect(isJourneyShelfMedal('CV localised'), isFalse);

    final shelf = dualAxisBadges(
      journeyBadges: [
        'Stage 1 complete',
        'Wealth basics',
        'Visa Veteran',
        'CV localised',
      ],
      shelfOnly: true,
    );
    expect(shelf.map((b) => b.id).toList(), [
      'Stage 1 complete',
      'Visa Veteran',
    ]);

    final all = dualAxisBadges(
      journeyBadges: ['Stage 1 complete', 'Wealth basics'],
      shelfOnly: false,
    );
    expect(all.length, 2);
  });

  test('ReputationSnapshot round-trips through Firestore map', () {
    const snap = ReputationSnapshot(
      points: 60,
      trustScore: 12.5,
      tier: ReputationTier.silver,
      helpfulCount: 8,
      level: 3,
      topBadgeId: 'Visa Veteran',
      strikes: 1,
    );
    final loaded = ReputationSnapshot.fromFirestore(snap.toFirestore());
    expect(loaded.strikes, 1);
    expect(loaded.points, 60);
    expect(loaded.tier, ReputationTier.silver);
    expect(loaded.topBadgeId, 'Visa Veteran');
  });

  test('communityTrustPercentLabel stays Building until evidence', () {
    expect(
      communityTrustPercentLabel(
        trustScore: 40,
        helpfulCount: 0,
        aiVerifiedCount: 0,
      ),
      'Building',
    );
    expect(
      communityTrustPercentLabel(
        trustScore: 12.5,
        helpfulCount: 5,
        aiVerifiedCount: 0,
      ),
      '12.5%',
    );
    expect(
      communityTrustPercentLabel(
        trustScore: 20,
        helpfulCount: 0,
        aiVerifiedCount: 2,
      ),
      '20%',
    );
  });

  test('Silver accent and Sovereign listing clamps match GDS unlocks', () {
    expect(
      normalizeProfileAccent(
        tier: ReputationTier.member,
        accent: 'goldWash',
      ),
      'standard',
    );
    expect(
      normalizeProfileAccent(
        tier: ReputationTier.silver,
        accent: 'goldWash',
      ),
      'goldWash',
    );
    expect(
      normalizeProfileAccent(
        tier: ReputationTier.gold,
        accent: 'not-a-theme',
      ),
      'standard',
    );
    expect(
      normalizeMentorshipListingActive(
        tier: ReputationTier.gold,
        active: true,
      ),
      isFalse,
    );
    expect(
      normalizeMentorshipListingActive(
        tier: ReputationTier.sovereign,
        active: true,
      ),
      isTrue,
    );
    expect(reputationTierAllowsProfileAccent(ReputationTier.member), isFalse);
    expect(reputationTierAllowsProfileAccent(ReputationTier.silver), isTrue);
    expect(
      reputationTierAllowsMentorshipListing(ReputationTier.sovereign),
      isTrue,
    );
  });
}
