import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/feature_flags.dart';
import 'package:gudgide/core/user_profile.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/features/journey/journey_plan_access.dart';

void main() {
  test('Free members can open Stage 1 tasks but not Stages 2–7', () {
    expect(
      journeyTaskOpenForPlan(
        stageStatus: JourneyStageUiStatus.active,
        stageId: 'stage-1',
        isPlus: false,
      ),
      isTrue,
    );
    expect(
      journeyTaskOpenForPlan(
        stageStatus: JourneyStageUiStatus.active,
        stageId: 'stage-2',
        isPlus: false,
      ),
      isFalse,
    );
    expect(
      journeyTaskOpenForPlan(
        stageStatus: JourneyStageUiStatus.skippedUnverified,
        stageId: 'stage-3',
        isPlus: false,
      ),
      isFalse,
    );
  });

  test('Plus members open any stage that is active or on backfill', () {
    expect(
      journeyTaskOpenForPlan(
        stageStatus: JourneyStageUiStatus.active,
        stageId: 'stage-5',
        isPlus: true,
      ),
      isTrue,
    );
    expect(
      journeyTaskOpenForPlan(
        stageStatus: JourneyStageUiStatus.skippedUnverified,
        stageId: 'stage-2',
        isPlus: true,
      ),
      isTrue,
    );
  });

  test('a locked stage stays closed for everyone', () {
    for (final isPlus in [true, false]) {
      expect(
        journeyTaskOpenForPlan(
          stageStatus: JourneyStageUiStatus.locked,
          stageId: 'stage-1',
          isPlus: isPlus,
        ),
        isFalse,
      );
    }
  });

  test('isPlusMember reads the profile tier, roles, and Plus-for-all switch', () {
    // Why: with Plus-for-all off, Free-stored profiles stay Free until IAP
    // (unless staff / superAdmin dual-hat).
    expect(isPlusMember(UserProfile(uid: 'u1')), isFalse);
    expect(
      isPlusMember(UserProfile(uid: 'u1', planTier: PlanTier.plus)),
      isTrue,
    );
    expect(
      isPlusMember(UserProfile(uid: 'u1'), roles: const ['staff']),
      isTrue,
    );
    expect(
      isPlusMember(UserProfile(uid: 'u1'), roles: const ['superAdmin']),
      isTrue,
    );
    expect(FeatureFlags.plusForAllUntilPayments, isFalse);
  });

  test('journeyNeedsMarkArrived when Stage 3 done and Stage 4 locked', () {
    final progress = JourneyProgress(
      activeStageId: 'stage-3',
      stageStatus: {
        'stage-3': JourneyStageUiStatus.completed,
        'stage-4': JourneyStageUiStatus.locked,
      },
    );
    expect(journeyNeedsMarkArrived(progress), isTrue);

    progress.arrivedAt = DateTime.now();
    expect(journeyNeedsMarkArrived(progress), isFalse);
  });
}
