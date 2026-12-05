import 'package:gudgide/core/gudgide_voice.dart';

/// Stable ids and copy for the shell spotlight tour.
enum CoachTourStepId {
  welcome,
  navChat,
  navDiscover,
  navJourney,
  navWorkspace,
  navProfile,
  chatComposer,
  profileHelp,
}

/// One spotlight step — optional tab switch + target key id + copy.
class CoachTourStep {
  const CoachTourStep({
    required this.id,
    required this.title,
    required this.body,
    this.features = const [],
    this.tabIndex,
    this.targetId,
    this.holePadding = 10,
  });

  final CoachTourStepId id;
  final String title;
  final String body;

  /// Short key-feature callouts for menu steps (empty for welcome / tip steps).
  final List<String> features;

  /// Shell [IndexedStack] index to select before measuring (null = leave as-is).
  final int? tabIndex;

  /// Lookup key in [CoachTourTargets] — null means centered welcome (no hole).
  final CoachTourStepId? targetId;

  final double holePadding;
}

/// Ordered shell tour — five nav tabs, then Chat composer + Profile Help.
///
/// Spoken voice lives in [GudgideTourVoice]; this list owns order and targets.
List<CoachTourStep> coachTourSteps() => const [
      CoachTourStep(
        id: CoachTourStepId.welcome,
        title: GudgideTourVoice.welcomeTitle,
        body: GudgideTourVoice.welcomeBody,
      ),
      CoachTourStep(
        id: CoachTourStepId.navChat,
        title: GudgideTourVoice.chatTitle,
        body: GudgideTourVoice.chatBody,
        features: GudgideTourVoice.chatFeatures,
        tabIndex: 0,
        targetId: CoachTourStepId.navChat,
        holePadding: 14,
      ),
      CoachTourStep(
        id: CoachTourStepId.navDiscover,
        title: GudgideTourVoice.discoverTitle,
        body: GudgideTourVoice.discoverBody,
        features: GudgideTourVoice.discoverFeatures,
        tabIndex: 1,
        targetId: CoachTourStepId.navDiscover,
        holePadding: 14,
      ),
      CoachTourStep(
        id: CoachTourStepId.navJourney,
        title: GudgideTourVoice.journeyTitle,
        body: GudgideTourVoice.journeyBody,
        features: GudgideTourVoice.journeyFeatures,
        tabIndex: 2,
        targetId: CoachTourStepId.navJourney,
        holePadding: 14,
      ),
      CoachTourStep(
        id: CoachTourStepId.navWorkspace,
        title: GudgideTourVoice.workspaceTitle,
        body: GudgideTourVoice.workspaceBody,
        features: GudgideTourVoice.workspaceFeatures,
        tabIndex: 3,
        targetId: CoachTourStepId.navWorkspace,
        holePadding: 14,
      ),
      CoachTourStep(
        id: CoachTourStepId.navProfile,
        title: GudgideTourVoice.profileTitle,
        body: GudgideTourVoice.profileBody,
        features: GudgideTourVoice.profileFeatures,
        tabIndex: 4,
        targetId: CoachTourStepId.navProfile,
        holePadding: 14,
      ),
      CoachTourStep(
        id: CoachTourStepId.chatComposer,
        title: GudgideTourVoice.composerTitle,
        body: GudgideTourVoice.composerBody,
        tabIndex: 0,
        targetId: CoachTourStepId.chatComposer,
        holePadding: 12,
      ),
      CoachTourStep(
        id: CoachTourStepId.profileHelp,
        title: GudgideTourVoice.helpTitle,
        body: GudgideTourVoice.helpBody,
        tabIndex: 4,
        targetId: CoachTourStepId.profileHelp,
        holePadding: 12,
      ),
    ];
