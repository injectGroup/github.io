import 'package:gudgide/core/feature_flags.dart';
import 'package:gudgide/core/user_profile.dart';
import 'package:gudgide/features/journey/journey_models.dart';

/// Journey preview paywall: Stage 1 is free; Stages 2–7 need gudgide Plus.
///
/// Why: firestore.rules rejects a Free member writing a Stage 2+ task unless
/// its status is `locked` (`isStage1TaskId`, task ids `s1-…`). The client must
/// never open those tasks for Free, or onboarding and stage completion writes
/// would be denied.
const String kJourneyFreePreviewStageId = 'stage-1';

/// Why also FeatureFlags: until full subscription ships, every member is Plus
/// even when the stored Firestore tier is still `free`.
bool isPlusMember(UserProfile profile) =>
    FeatureFlags.plusForAllUntilPayments || profile.planTier == PlanTier.plus;

bool journeyStageUnlockedFor({required String stageId, required bool isPlus}) =>
    isPlus || stageId == kJourneyFreePreviewStageId;

/// Task is actionable when its stage is open (active or backfill) and the plan
/// covers that stage. Locked stages stay locked for everyone.
bool journeyTaskOpenForPlan({
  required JourneyStageUiStatus stageStatus,
  required String stageId,
  required bool isPlus,
}) {
  final bool stageIsOpen =
      stageStatus == JourneyStageUiStatus.active ||
      stageStatus == JourneyStageUiStatus.skippedUnverified;
  return stageIsOpen &&
      journeyStageUnlockedFor(stageId: stageId, isPlus: isPlus);
}
