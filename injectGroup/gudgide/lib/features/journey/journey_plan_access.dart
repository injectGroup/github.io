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
/// Why roles: gudgide staff / superAdmin are subscription-exempt (ops dual-hat).
/// Keep in step with `planAccessTier` and firestore.rules `isPlusMember()`.
bool isPlusMember(
  UserProfile profile, {
  List<String> roles = const [],
}) =>
    FeatureFlags.plusForAllUntilPayments ||
    profile.planTier == PlanTier.plus ||
    roles.contains('staff') ||
    roles.contains('superAdmin');

/// Chat Journey rooms: paid Plus, Plus-for-all switch, or staff dual-hat.
bool canAccessJourneyChatRooms(
  UserProfile profile, {
  required List<String> roles,
}) =>
    isPlusMember(profile, roles: roles);

bool journeyStageUnlockedFor({required String stageId, required bool isPlus}) =>
    isPlus || stageId == kJourneyFreePreviewStageId;

/// Effective stage pill for Free: Stages 2–7 look locked (Plus) even when the
/// stored journey was completed during Plus-for-all.
JourneyStageUiStatus effectiveJourneyStageStatus({
  required JourneyStageUiStatus stored,
  required String stageId,
  required bool isPlus,
}) {
  if (stored == JourneyStageUiStatus.comingSoon) return stored;
  if (!journeyStageUnlockedFor(stageId: stageId, isPlus: isPlus)) {
    return JourneyStageUiStatus.locked;
  }
  return stored;
}

/// Legacy stuck state: Stage 3 fully verified but Stage 4 still locked and
/// arrival was never stamped (pre–confirm-arrived curriculum).
///
/// Why: new members mark arrived inside Stage 3 (`s3-confirm-arrived`); this
/// helper remains for repair / tests only.
bool journeyNeedsMarkArrived(JourneyProgress progress) {
  if (progress.arrivedAt != null) return false;
  if (progress.statusFor('stage-4') != JourneyStageUiStatus.locked) {
    return false;
  }
  if (progress.statusFor('stage-3') == JourneyStageUiStatus.completed) {
    return true;
  }
  final stage3Tasks = progress.tasksForStage('stage-3');
  return stage3Tasks.isNotEmpty &&
      stage3Tasks.every((t) => t.status == JourneyTaskStatus.verified);
}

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
