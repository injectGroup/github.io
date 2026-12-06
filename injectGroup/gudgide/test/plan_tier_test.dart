import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/feature_flags.dart';
import 'package:gudgide/core/user_profile.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/features/journey/journey_plan_access.dart';

void main() {
  final now = DateTime.utc(2026, 11, 19, 10);

  test('a stored Free tier stays Free whatever the expiry says', () {
    expect(
      planTierFor(storedTier: 'free', planExpiresAt: null, now: now),
      PlanTier.free,
    );
    expect(
      planTierFor(storedTier: null, planExpiresAt: null, now: now),
      PlanTier.free,
    );
  });

  test('an open-ended Plus grant without an expiry stays Plus', () {
    expect(
      planTierFor(storedTier: 'plus', planExpiresAt: null, now: now),
      PlanTier.plus,
    );
  });

  test('a prepaid pass is Plus until planExpiresAt, then Free', () {
    final live = Timestamp.fromDate(now.add(const Duration(days: 3)));
    final expired = Timestamp.fromDate(now.subtract(const Duration(days: 1)));
    expect(
      planTierFor(storedTier: 'plus', planExpiresAt: live, now: now),
      PlanTier.plus,
    );
    expect(
      planTierFor(storedTier: 'plus', planExpiresAt: expired, now: now),
      PlanTier.free,
    );
  });

  test('a DateTime expiry is read the same way as a Timestamp', () {
    expect(
      planTierFor(
        storedTier: 'plus',
        planExpiresAt: now.subtract(const Duration(hours: 1)),
        now: now,
      ),
      PlanTier.free,
    );
  });

  test('the profile reads an expired pass as Free', () {
    final profile = UserProfile.fromFirestore({
      'planTier': 'plus',
      'planExpiresAt': Timestamp.fromDate(
        DateTime.now().subtract(const Duration(days: 2)),
      ),
    }, uid: 'u1');
    // Why: Plus-for-all is off — expired prepaid passes fall back to Free.
    expect(profile.planTier, PlanTier.free);
    expect(FeatureFlags.plusForAllUntilPayments, isFalse);
  });

  test('Journey chat follows Plus entitlement only (no staff gift)', () {
    final free = UserProfile.fromFirestore({'planTier': 'free'}, uid: 'u1');
    expect(canAccessJourneyChatRooms(free, roles: const []), isFalse);
    expect(
      canAccessJourneyChatRooms(free, roles: const ['staff']),
      isFalse,
    );
    expect(
      canAccessJourneyChatRooms(free, roles: const ['superAdmin']),
      isFalse,
    );
    final plus = UserProfile.fromFirestore({'planTier': 'plus'}, uid: 'u2');
    expect(canAccessJourneyChatRooms(plus, roles: const []), isTrue);
  });

  test('Free members see Stages 2–7 as locked even if previously completed', () {
    expect(
      effectiveJourneyStageStatus(
        stored: JourneyStageUiStatus.completed,
        stageId: 'stage-7',
        isPlus: false,
      ),
      JourneyStageUiStatus.locked,
    );
    expect(
      effectiveJourneyStageStatus(
        stored: JourneyStageUiStatus.completed,
        stageId: 'stage-7',
        isPlus: true,
      ),
      JourneyStageUiStatus.completed,
    );
    expect(
      effectiveJourneyStageStatus(
        stored: JourneyStageUiStatus.completed,
        stageId: 'stage-1',
        isPlus: false,
      ),
      JourneyStageUiStatus.completed,
    );
  });
}
