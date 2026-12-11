/// Gudgide product voice — friendly host, simple English.
///
/// Why: one home for tone rules + short coach/tour copy so the shell tour
/// (and later surfaces) stay warm instead of robotic AI product-speak.
library;

/// Tone rules for writers and LLM prompt authors.
abstract final class GudgideVoice {
  /// One-line brief for prompts and design notes.
  static const String summary =
      'Be a friendly host. Use short, simple English. Sound like a helpful '
      'person — never like a product brochure or AI script.';

  /// Positive habits for in-app coach copy.
  static const List<String> doSay = [
    'Short sentences.',
    'Talk to the member with you / your.',
    'One idea per line of copy.',
    'A light emoji when it clarifies mood (👋 💬 🗺️) — never decorate every word.',
  ];

  /// Phrases and habits to drop.
  static const List<String> avoid = [
    'Robotic openers ("This is your gudgide shell", "tailored to your corridor").',
    'Jargon stacks without plain meaning.',
    'Emoji spam, or emoji inside chrome buttons (Skip / Next / Got it).',
  ];
}

/// Shared chrome labels for coach-style overlays.
abstract final class GudgideVoiceChrome {
  static const String skip = 'Skip';
  static const String next = 'Next';
  static const String done = 'Got it';
  static const String back = 'Back';
}

/// Shell spotlight tour titles and bodies.
///
/// Keep step ids / order in [coachTourSteps]; only the spoken voice lives here.
/// Menu steps also expose short [features] lists so the coach card can
/// highlight what matters inside each tab.
abstract final class GudgideTourVoice {
  static const String welcomeTitle = 'Hey, welcome 👋';
  static const String welcomeBody =
      'Quick look at each tab and its main tools. Skip anytime if you already know your way.';

  static const String chatTitle = 'Chat 💬';
  static const String chatBody =
      'Talk with members on your corridor, or call the guide when you need a clear answer.';
  static const List<String> chatFeatures = [
    'Community rooms by Journey stage',
    '@gudgide for guided answers',
    'Official links under AI replies',
  ];

  static const String discoverTitle = 'Discover 🔎';
  static const String discoverBody =
      'Browse what is near you and the national essentials for settling in.';
  static const List<String> discoverFeatures = [
    'Near Me amenities by address',
    'Settlement Essentials directory',
    'Category filters on Near Me',
  ];

  static const String journeyTitle = 'Journey 🗺️';
  static const String journeyBody =
      'Your relocation path — work stage by stage, with help on every task.';
  static const List<String> journeyFeatures = [
    'Stages and tasks',
    'Actions (pathway, target, dossier)',
    'Badges for milestones',
  ];

  static const String workspaceTitle = 'Workspace 📅';
  static const String workspaceBody =
      'Keep deadlines, goals, notes, and papers in one place.';
  static const List<String> workspaceFeatures = [
    'Calendar and streak',
    'Goals and check-ins',
    'Notes and Documents vault',
  ];

  static const String profileTitle = 'Profile 👤';
  static const String profileBody =
      'Your identity hub — finish registration, pin wins, and open Account tools.';
  static const List<String> profileFeatures = [
    'Progress Card and badges',
    'Identity and completion',
    'Account → Settings and Help',
  ];

  static const String composerTitle = 'Say hello ✍️';
  static const String composerBody =
      'Type here to message the community, or @gudgide to call the guide.';

  static const String helpTitle = 'Come back anytime 🔄';
  static const String helpBody =
      'Want this tour again? Open Help from Profile → Account and tap Take a tour. '
      'Complete your profile details to continue.';
}

/// Journey Overview / Guided path / Between Stages member copy.
///
/// Why: keep Journey tone in one place — never engineering meta-phrases in UI.
abstract final class GudgideJourneyVoice {
  static const String overviewLabel = 'Overview';
  /// Guided story lane — same product noun as Overview stage rows (not “Chapters”).
  static const String guidedLabel = 'Stages';

  static const String chaptersClose = 'Back to Overview';
  static const String chaptersContinue = 'Continue';
  static const String chaptersStart = 'Start';
  static const String chaptersNotNow = 'Not now';
  static const String chaptersChangePath = 'Change path';
  static const String chaptersFutureLocked =
      'Finish this stage first ✨ — or open Overview for the full map.';

  static const String chaptersB1Title = 'Welcome to your Journey 🗺️';
  static const String chaptersB1Body =
      'Stages walks you one at a time. Want the full map anytime? '
      'Overview is one tap away.';
  static const String chaptersB1PathPrefix = 'You’re on the';

  static const String chaptersB2Title = 'When do you plan to travel? 📅';

  static const String chaptersWelcomeBackTitle =
      'Welcome back, you overachiever 😏';
  static const String chaptersWelcomeBackBody =
      'Choose a stage on the rail above and continue whenever you’re ready — '
      'this Journey stays with you.';
  static const String chaptersPickStageTitle = 'Pick a stage 🗺️';
  static const String chaptersPickStageBody =
      'Tap any stage on the list — or use the rail above — and keep moving.';
  static const String chaptersPickStepTitle = 'Pick a step';
  static const String chaptersPickStepBody =
      'Open any step you need. New ones move your stage forward.';
  /// Past-stage rail peek — no “you cleared this” recap.
  static const String chaptersSeekPastBody =
      'Still yours anytime. Continue to open a step, or pick another stage '
      'on the rail.';
  static const String chaptersStepDone = 'Done · open again';
  static const String chaptersStepContinue = 'Continue';
  static const String chaptersStepRevision = 'Needs update';
  static const String chaptersB2Body =
      'Even if you’ve done nothing yet — a rough date helps your plan. '
      'You can change it later.';
  static const String chaptersB2Save = 'Save date';
  static const String chaptersB2Skip = 'I don’t have one yet';

  static const String chaptersStageIntroContinue = 'Enter stage';
  static const String chaptersStageIntroBody =
      'Here we cover the basics so you don’t miss something expensive or '
      'forget a check. Ready when you are.';

  static const String chaptersTaskCueTitle = 'Next up';
  static const String chaptersTaskCueBody =
      'Same companion chat as Overview. Finish the step to move on — '
      'closing early keeps you here.';

  static const String chaptersMedalTitle = 'Stage cleared 🎉';
  static const String chaptersMedalBody =
      'Nice work — that medal is yours. Share only if you want.';
  static const String chaptersMedalContinue = 'Continue';
  static const String chaptersMedalShareAsk =
      'Want to share stage wins in community chat when you earn them?';
  static const String chaptersMedalShareEnable = 'Share stage wins';

  static const String chaptersRevisionTitle = 'Quick update needed 🔄';
  static const String chaptersRevisionBody =
      'Something earlier changed. Review this step when you’re ready — '
      'no rush.';
  static const String chaptersRevisionCta = 'Review change';
  static const String chaptersRevisionLater = 'Later';

  static const String chaptersSelfAttestTitle = 'Mark as done';
  static const String chaptersSelfAttestBody =
      'You can self-report this step, or submit proof instead for a stronger record.';
  static const String chaptersSelfAttestProof = 'Submit proof instead';

  static const String chaptersLockedPlusTitle = 'Plus unlocks more stages ✨';
  static const String chaptersLockedPlusBody =
      'Stage 1 stays free. Stages 2–7 come with gudgide Plus — see the plan when you’re ready.';
  static const String chaptersLockedSoonTitle = 'Coming soon';
  static const String chaptersLockedSoonBody =
      'This stage isn’t open yet. Overview shows what’s ready today.';
  static const String chaptersLockedDateTitle = 'Not quite yet ⏳';
  static const String chaptersLockedDateBody =
      'The next stage opens when your real-world dates allow. '
      'Between Stages keeps one ACT warm meanwhile.';
  static const String chaptersLockedNotify = 'Got it';

  static const String betweenStagesChaptersTitle = 'Between stages ⏳';
  static const String betweenStagesChaptersBody =
      'You’re on track. One real-world date to watch — or a quiet prep step if you like.';

  static const String plusLockedTitle = 'Plus unlocks the next stages';
  static const String plusLockedBody =
      'Stage 1 stays free. Stages 2–7 are part of gudgide Plus — see the plan when you are ready.';
  static const String plusLockedCta = 'See Plus';

  static const String comingSoonTitle = 'Coming soon';
  static const String comingSoonBody =
      'This stage is not open yet. Open the map for what’s ready today.';

  static const String switchToOverview = 'Back to Overview';
  static const String mapTooltip = 'Journey Overview';

  static const String betweenStagesTitle = 'Between Stages';
  static const String betweenStagesBody =
      'Your stage work is clear for now. While you wait on real-world dates, '
      'keep one ACT warm — or peek at a prepare step.';
  static const String betweenStagesOpenActPrefix = 'Coming up:';
  static const String betweenStagesDaysAhead =
      'About {days} day(s) until your reminder.';
  static const String betweenStagesDaysPast =
      'That reminder date has passed — update it in Workspace if you still need it.';
  static const String betweenStagesReviewReminder = 'Review reminder in Workspace';
  static const String betweenStagesPreparePrefix = 'Prepare quietly:';
  static const String betweenStagesPrepareHint =
      'Optional next-stage prep — it won’t skip the wait.';
  static const String betweenStagesPrepareCta = 'Open prepare step';
  static const String betweenStagesPeerTeaser =
      'Others on your corridor are waiting on logistics too — open Lounge when you want company.';
  static const String betweenStagesWorkspaceHint =
      'Open Workspace → Calendar to adjust this reminder.';
}
