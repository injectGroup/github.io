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
    this.tabIndex,
    this.targetId,
    this.holePadding = 10,
  });

  final CoachTourStepId id;
  final String title;
  final String body;

  /// Shell [IndexedStack] index to select before measuring (null = leave as-is).
  final int? tabIndex;

  /// Lookup key in [CoachTourTargets] — null means centered welcome (no hole).
  final CoachTourStepId? targetId;

  final double holePadding;
}

/// Ordered shell tour — five nav tabs, then Chat composer + Profile Help.
List<CoachTourStep> coachTourSteps() => const [
      CoachTourStep(
        id: CoachTourStepId.welcome,
        title: 'Welcome home',
        body:
            'This is your gudgide shell. A short tour shows what each tab is for — skip anytime.',
      ),
      CoachTourStep(
        id: CoachTourStepId.navChat,
        title: 'Chat',
        body:
            'Talk with the AI team and community. Ask questions or @gudgide for guided answers.',
        tabIndex: 0,
        targetId: CoachTourStepId.navChat,
        holePadding: 14,
      ),
      CoachTourStep(
        id: CoachTourStepId.navDiscover,
        title: 'Discover',
        body:
            'Browse services, meetups, and directory listings tailored to your corridor.',
        tabIndex: 1,
        targetId: CoachTourStepId.navDiscover,
        holePadding: 14,
      ),
      CoachTourStep(
        id: CoachTourStepId.navJourney,
        title: 'Journey',
        body:
            'Follow stages, actions, and badges that track your migration and settlement path.',
        tabIndex: 2,
        targetId: CoachTourStepId.navJourney,
        holePadding: 14,
      ),
      CoachTourStep(
        id: CoachTourStepId.navWorkspace,
        title: 'Workspace',
        body:
            'Plan your day on the calendar — notes and rescue sit alongside your agenda.',
        tabIndex: 3,
        targetId: CoachTourStepId.navWorkspace,
        holePadding: 14,
      ),
      CoachTourStep(
        id: CoachTourStepId.navProfile,
        title: 'Profile',
        body:
            'Identity, plan, settings, and shortcuts — finish registration here when needed.',
        tabIndex: 4,
        targetId: CoachTourStepId.navProfile,
        holePadding: 14,
      ),
      CoachTourStep(
        id: CoachTourStepId.chatComposer,
        title: 'Say hello',
        body:
            'Type in the composer to message the community or call the guide with @gudgide.',
        tabIndex: 0,
        targetId: CoachTourStepId.chatComposer,
        holePadding: 12,
      ),
      CoachTourStep(
        id: CoachTourStepId.profileHelp,
        title: 'Replay anytime',
        body:
            'Open the Profile menu (top right) and choose Help whenever you want '
            'this tour again — Take a tour is there.',
        tabIndex: 4,
        targetId: CoachTourStepId.profileHelp,
        holePadding: 12,
      ),
    ];
