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
