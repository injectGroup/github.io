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

  test('trust score only rises from help and is bounded', () {
    final low = trustScoreFor(helpfulCount: 0, aiVerifiedCount: 0);
    final high = trustScoreFor(helpfulCount: 200, aiVerifiedCount: 80);
    expect(low, 50);
    expect(high, lessThanOrEqualTo(99.5));
    expect(high, greaterThan(low));
  });

  test('each strike takes 10 off the trust score, never below the floor', () {
    expect(trustScoreFor(helpfulCount: 0, aiVerifiedCount: 0, strikes: 1), 40);
    expect(trustScoreFor(helpfulCount: 0, aiVerifiedCount: 0, strikes: 3), 20);
    expect(
      trustScoreFor(helpfulCount: 0, aiVerifiedCount: 0, strikes: 9),
      kTrustScoreFloor,
    );
    // Penalty applies to the capped score, so heavy helpers still feel it.
    expect(
      trustScoreFor(helpfulCount: 500, aiVerifiedCount: 500, strikes: 1),
      89.5,
    );
  });

  test('later help keeps the strike penalty on the score', () {
    final struck = const ReputationSnapshot(strikes: 2, trustScore: 30);
    final helped = applyReputationDelta(
      struck,
      delta: pointsForPeerReaction(),
      peerHelpful: true,
    );
    expect(helped.strikes, 2);
    expect(helped.trustScore, closeTo(30.4, 0.1));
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

  test('ReputationSnapshot round-trips through Firestore map', () {
    const snap = ReputationSnapshot(
      points: 60,
      trustScore: 55.5,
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
}
