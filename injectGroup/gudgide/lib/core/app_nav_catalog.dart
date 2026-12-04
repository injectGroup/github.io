/// Shared product map for Help tutorials and AI in-app deep links.
///
/// Why: Help copy and `get_app_guide` must stay aligned — one id drives both
/// the written manual and tappable `appActions` chips.
library;

import 'package:gudgide/core/feature_flags.dart';

/// How the shell should open this surface after switching tabs if needed.
enum AppNavOpen {
  /// Bottom-nav tab only (no pushed route).
  tabOnly,

  /// Profile → Account → Settings.
  settings,

  /// Profile → Plan (works card).
  plan,

  /// Profile → Account → Help & Support.
  help,

  /// Progress Card sheet (catalog id stays profile.player_card for deep links).
  playerCard,

  /// Workspace → Notes.
  notes,

  /// Workspace → Documents.
  documents,

  /// Workspace → Goals.
  goals,

  /// Legal: Terms and Conditions.
  legalTerms,

  /// Legal: Customer Protection.
  legalProtection,

  /// Legal: Privacy Policy.
  legalPrivacy,

  /// Legal: Community Rules.
  legalCommunityRules,

  /// Help → Your data & rights hub.
  rightsHub,

  /// Help → Rights request form.
  rightsRequest,

  /// Spotlight coach tour (Help → Take a tour).
  tour,

  /// Journey → Share dossier sheet.
  shareDossier,

  /// Shell notification center (gold strip / deep-link screen).
  notifications,
}

/// One tutorial / deep-link target in the member product.
class AppNavEntry {
  const AppNavEntry({
    required this.id,
    required this.menu,
    required this.title,
    required this.whyItExists,
    required this.howToUse,
    this.tip,
    this.tabIndex,
    this.open = AppNavOpen.tabOnly,
  });

  /// Stable id used by AI `appActions[].target` and Help rows.
  final String id;

  /// Top-level menu label shown in Help (British English).
  final String menu;

  /// Short section title.
  final String title;

  /// Why we built this surface — plain language for members.
  final String whyItExists;

  /// How to use it step by step.
  final String howToUse;

  /// Optional extra tip.
  final String? tip;

  /// Shell tab index (0 Chat … 4 Profile). Null for pure pushed routes
  /// that still land on a tab first when [tabIndex] is set via parent.
  final int? tabIndex;

  final AppNavOpen open;

  /// Label for AI / Help action chips.
  String get actionLabel => title;
}

/// Canonical member catalog (Admin excluded).
abstract final class AppNavCatalog {
  static const List<AppNavEntry> all = [
    // ——— Chat ———
    AppNavEntry(
      id: 'chat.home',
      menu: 'Chat',
      title: 'Community chat',
      whyItExists:
          'Chat is where you ask questions, get GOV.UK facts from the gudgide AI, '
          'and learn from other members on the same corridor.',
      howToUse:
          'Open the Chat tab. Finish identity on Profile first (100%) so the room '
          'unlocks. Type a question, or mention @gudgide / @ai when you want the '
          'guide to reply in the room.',
      tip: 'Keep phone numbers and WhatsApp out of chat — we escalate personalised '
          'immigration advice to official sources.',
      tabIndex: 0,
    ),
    AppNavEntry(
      id: 'chat.rooms',
      menu: 'Chat',
      title: 'Journey chat rooms',
      whyItExists:
          'Rooms group people by stage of the move (launchpad, arrival, later life) '
          'so advice stays relevant to where you are.',
      howToUse:
          'On Chat, tap the room picker under the header. Choose a UK or Nigeria '
          'room that matches your Journey stage range.',
      tabIndex: 0,
    ),
    AppNavEntry(
      id: 'chat.composer',
      menu: 'Chat',
      title: 'Message composer',
      whyItExists:
          'The composer is your main way to talk to the community and the AI guide.',
      howToUse:
          'Type at the bottom of Chat and send. Use clear questions. Official '
          'source links appear as numbered steps under the AI reply when available.',
      tabIndex: 0,
    ),
    AppNavEntry(
      id: 'chat.citations',
      menu: 'Chat',
      title: 'Official resources in replies',
      whyItExists:
          'We show allowlisted government and trusted links so you can check facts '
          'yourself, not just take our word for it.',
      howToUse:
          'Under an AI message, open each numbered resource step. Tick them off as '
          'you read. In-app “Open …” chips jump to the matching screen in gudgide.',
      tabIndex: 0,
    ),

    // ——— Discover ———
    AppNavEntry(
      id: 'discover.home',
      menu: 'Discover',
      title: 'Discover directory',
      whyItExists:
          'Discover has two layers: Near Me (amenities near your address) and '
          'Settlement Essentials (national immigration, NHS, safety, and consular resources).',
      howToUse:
          'Open Discover. Set your address if needed, choose Near Me or Essentials, then browse listings.',
      tabIndex: 1,
    ),
    AppNavEntry(
      id: 'discover.listings',
      menu: 'Discover',
      title: 'Listings',
      whyItExists:
          'Listings are the practical directory entries you can open for detail and intros.',
      howToUse:
          'In Discover → Listings, tap a row to read its details.',
      tabIndex: 1,
    ),
    // Why: Meet & Greet is a partner/venue feature, hidden in v1 (FeatureFlags.companyListings).
    if (FeatureFlags.companyListings)
      AppNavEntry(
        id: 'discover.meet_greet',
        menu: 'Discover',
        title: 'Meet & Greet',
        whyItExists:
            'Meet & Greet will offer arrival hospitality later. The waitlist captures '
            'interest while venues are still coming soon.',
        howToUse:
            'In Discover → Meet & Greet, join the waitlist or send interest feedback '
            'so we know which cities matter most.',
        tip: 'This is not a live booking product yet.',
        tabIndex: 1,
      ),
    AppNavEntry(
      id: 'discover.categories',
      menu: 'Discover',
      title: 'Categories',
      whyItExists:
          'Categories help you scan Near Me by type (faith, food, care, legal, health, and more).',
      howToUse:
          'On Discover → Near Me, use the bottom category bar to filter listings.',
      tabIndex: 1,
    ),

    // ——— Journey ———
    AppNavEntry(
      id: 'journey.home',
      menu: 'Journey',
      title: 'Journey overview',
      whyItExists:
          'Journey is your stage-by-stage relocation curriculum — clear next steps '
          'tied to your pathway.',
      howToUse:
          'Open the Journey tab. Overview shows your active stage (and target when set); '
          'then work through Stages and tasks.',
      tabIndex: 2,
    ),
    AppNavEntry(
      id: 'journey.actions',
      menu: 'Journey',
      title: 'Journey actions',
      whyItExists:
          'Actions let you steer the guide (pathway, arrival target, dossier sharing) '
          'without digging through Settings alone.',
      howToUse:
          'In Journey → Actions you can change guide settings, set an arrival target, '
          'share your dossier, mark arrived, toggle stage-win sharing, or open Plan.',
      tabIndex: 2,
    ),
    AppNavEntry(
      id: 'journey.stages',
      menu: 'Journey',
      title: 'Stages and tasks',
      whyItExists:
          'Seven stages take you from route clarity through arrival and later life. '
          'Tasks teach, collect proof, or check your work against official sources.',
      howToUse:
          'Expand a stage under Journey → Stages. Tap a task to open the workspace '
          'sheet: the companion explains why it matters in chat, then submit or mark learn-complete.',
      tip: 'Stages 6–7 are education-only for now (no remittance or investment product).',
      tabIndex: 2,
    ),
    AppNavEntry(
      id: 'journey.badges',
      menu: 'Journey',
      title: 'Journey badges',
      whyItExists:
          'Badges make your relocation progress visible — they mark milestones you '
          'finish on the Journey curriculum (Axis A — “I did it”) and, later, how '
          'you help others in chat (Axis B — “I help others”). Benefits: a clear '
          'sense of momentum, proof you can pin on your Progress Card, and a path '
          'toward community trust perks (themes and higher tiers).',
      howToUse:
          'Finish Journey stages and verified tasks to earn badges. They appear under '
          'Journey → Badges. Open Profile → Progress Card, tap the info (i) on Badges, '
          'and pin up to three favourites so peers see them on your card and in chat.',
      tip:
          'Badges are not payments or immigration status — they are progress and '
          'community trust signals inside gudgide.',
      tabIndex: 2,
    ),
    AppNavEntry(
      id: 'journey.dossier',
      menu: 'Journey',
      title: 'Share relocation dossier',
      whyItExists:
          'A dossier packages progress so family or partners can review '
          'without full account access.',
      howToUse:
          'From Journey → Actions choose Share dossier, or use Dossiers on Profile. '
          'Invite people and choose what they can see.',
      tabIndex: 2,
      open: AppNavOpen.shareDossier,
    ),
    AppNavEntry(
      id: 'journey.companion',
      menu: 'Journey',
      title: 'Journey companion',
      whyItExists:
          'Companion sits inside a task so you get short, task-aware help without leaving '
          'the worksheet — it may ask you questions as well as answer yours.',
      howToUse:
          'Open any Journey task. Message the companion in the sheet (ask or reply). '
          'It may draft text you can put into the form when verified rules apply.',
      tabIndex: 2,
    ),

    // ——— Workspace ———
    AppNavEntry(
      id: 'workspace.home',
      menu: 'Workspace',
      title: 'Workspace',
      whyItExists:
          'Workspace is your accountability calendar, research notes, and documents '
          'vault — deadlines from Journey and rules, plus papers you need on the road.',
      howToUse:
          'Open the Workspace tab. Use the bottom bar for Calendar, Goals, Documents, '
          'or Notes. On Calendar, switch Day / Week / Month and mark items done.',
      tabIndex: 3,
    ),
    AppNavEntry(
      id: 'workspace.calendar',
      menu: 'Workspace',
      title: 'Calendar and streak',
      whyItExists:
          'The calendar mirrors Journey tasks and rule-based lead times so important '
          'dates are hard to miss. Streaks reward consistency.',
      howToUse:
          'Change month with the header controls. Tap events on the selected day. '
          'Keep a steady streak by completing due items.',
      tabIndex: 3,
    ),
    AppNavEntry(
      id: 'workspace.notes',
      menu: 'Workspace',
      title: 'Smart Notes',
      whyItExists:
          'Private research scratchpad for links and scratch thoughts — personal '
          'details stay (unlike public chat). Journey can save notes here automatically.',
      howToUse:
          'On Workspace, open the Notes section. Paste or Save into the scratchpad '
          '(topics are tagged on save). Public community chat still strips personal details.',
      tabIndex: 3,
      open: AppNavOpen.notes,
    ),
    AppNavEntry(
      id: 'workspace.documents',
      menu: 'Workspace',
      title: 'Documents vault',
      whyItExists:
          'Keep a digital copy of high-value papers (passport, visa, TB, CAS/CoS) in '
          'one vault with pathway segments and optional name/date checks.',
      howToUse:
          'On Workspace, open Documents. Add a photo, then optionally run Check names '
          'and dates (Plus). Shared, Student, Work, and Travel filter one store.',
      tabIndex: 3,
      open: AppNavOpen.documents,
    ),
    AppNavEntry(
      id: 'workspace.goals',
      menu: 'Workspace',
      title: 'Goals and check-ins',
      whyItExists:
          'Durable savings and life targets (relocation fund, house, car, holiday) '
          'with monthly check-ins — planning only, not immigration advice.',
      howToUse:
          'On Workspace, open Goals. Create a goal with your own strategy and '
          'assumptions, then log check-ins. For peer logistics use Chat; for your '
          'own immigration case use an IAA-registered adviser.',
      tabIndex: 3,
      open: AppNavOpen.goals,
    ),
    AppNavEntry(
      id: 'workspace.rescue',
      menu: 'Workspace',
      title: 'Falling behind / rescue',
      whyItExists:
          'If deadlines pile up, we surface a rescue path so you can reset dates '
          'instead of silently failing the plan.',
      howToUse:
          'When the “Falling behind” card appears on Workspace, read the summary, '
          'then move the dates that slipped and ask the guide to help you re-plan.',
      tabIndex: 3,
    ),
    AppNavEntry(
      id: 'workspace.day_chat',
      menu: 'Workspace',
      title: 'Day conversation',
      whyItExists:
          'Day chat plans that day’s calendar and notes without bouncing back to Chat.',
      howToUse:
          'Select a day on Workspace Calendar, then tap the AI head in the action bar '
          'to open that day’s conversation. Confirm any calendar or note changes the '
          'guide proposes before they apply.',
      tabIndex: 3,
    ),

    // ——— Profile ———
    AppNavEntry(
      id: 'profile.home',
      menu: 'Profile',
      title: 'Profile home',
      whyItExists:
          'Profile is your identity hub: photo, name, completion progress, Plan, '
          'and dossiers — with Settings and Help in the Account card at the bottom.',
      howToUse:
          'Open the Profile tab. Tap the photo or Progress Card for milestones and badges. '
          'Scroll to Account for Settings and Help. Open Plan from the works cards; '
          'share a dossier from Share dossier.',
      tabIndex: 4,
    ),
    AppNavEntry(
      id: 'profile.identity',
      menu: 'Profile',
      title: 'Identity documents',
      whyItExists:
          'Community chat and some Discover features need 100% identity so we can '
          'reduce fraud and keep the room safer.',
      howToUse:
          'On Profile, complete primary UK or Nigeria details (phone, address, ID with '
          'photos). Add secondary country details if you also live or relocate there.',
      tip: 'UK: driving licence or passport. Nigeria: NIN or passport. Photo required.',
      tabIndex: 4,
    ),
    AppNavEntry(
      id: 'profile.completion',
      menu: 'Profile',
      title: 'Profile completion',
      whyItExists:
          'The progress bar shows how close you are to unlocking community features.',
      howToUse:
          'Check Profile → Profile completion progress. Use Edit corridor / guide to '
          'fix Settings when pathway or corridor needs a change.',
      tabIndex: 4,
    ),
    AppNavEntry(
      id: 'profile.player_card',
      menu: 'Profile',
      title: 'Progress Card',
      whyItExists:
          'Progress Card is your milestone hub: level, trust, impact metrics, and '
          'pinned badges. It exists so Journey wins and helpful community answers '
          'stay visible — not buried in a chip list — and so peers can recognise '
          'trusted members in chat.',
      howToUse:
          'From Profile, tap your photo or Progress Card. Review Impact, open the '
          'badge info (i) for what badges mean, pin up to three badges, and check '
          'tier unlocks as reputation grows.',
      tip:
          'Pin the three badges you are most proud of — they show on your card and '
          'as a nametag cue in community chat.',
      tabIndex: 4,
      open: AppNavOpen.playerCard,
    ),
    AppNavEntry(
      id: 'profile.account',
      menu: 'Profile',
      title: 'Account',
      whyItExists:
          'Settings and Help sit in a bottom Account card so Plan and dossiers '
          'are not duplicated on the page.',
      howToUse:
          'On Profile, scroll to Account. Tap Settings or Help.',
      tabIndex: 4,
    ),
    AppNavEntry(
      id: 'profile.notifications',
      menu: 'Profile',
      title: 'Notifications',
      whyItExists:
          'The notification centre keeps Journey, Workspace, dossier, and trust '
          'updates in one durable inbox — without a new bottom-nav tab.',
      howToUse:
          'When you have unread alerts, a solid gold bar with a counter appears '
          'at the top of every screen. Tap or pull it down to open a full-width '
          'gold notification dropdown over the app. Swipe a row right to mark '
          'read, left to delete. Turn delivery on or off in Settings → Notifications.',
      tip: 'Inbox alerts also send an OS push (FCM/APNs) when the app is closed.',
      tabIndex: 4,
      open: AppNavOpen.notifications,
    ),

    // ——— Settings ———
    AppNavEntry(
      id: 'settings.home',
      menu: 'Settings',
      title: 'Settings',
      whyItExists:
          'Settings hold guide market, pathway, Journey pin, household, appearance, '
          'and account controls in one place.',
      howToUse:
          'Profile → Account → Settings. Change nationalities, residence, corridor, pathway, '
          'Journey pin, readiness, appearance, and notifications. Sign out or delete '
          'account from the bottom.',
      tabIndex: 4,
      open: AppNavOpen.settings,
    ),
    AppNavEntry(
      id: 'settings.guide',
      menu: 'Settings',
      title: 'Guide settings',
      whyItExists:
          'Corridor, pathway, pin, and readiness decide which Journey tasks and rooms '
          'fit your situation.',
      howToUse:
          'In Settings → Guide, set corridor (UK or Nigeria market), pathway, Journey '
          'pin, and readiness. Changing pathway reseeds Journey stages.',
      tabIndex: 4,
      open: AppNavOpen.settings,
    ),
    AppNavEntry(
      id: 'settings.profile_fields',
      menu: 'Settings',
      title: 'Nationality and household',
      whyItExists:
          'Structured profile fields keep the AI honest about IELTS, TB, fees, and '
          'family context — we trust what you declare here.',
      howToUse:
          'In Settings add nationalities, travel passport, residence, UK destination, '
          'household now, and future family sponsorship if asked.',
      tabIndex: 4,
      open: AppNavOpen.settings,
    ),
    AppNavEntry(
      id: 'settings.appearance',
      menu: 'Settings',
      title: 'Appearance',
      whyItExists:
          'Light, dark, or system theme keeps the app comfortable on your device.',
      howToUse:
          'Settings → Appearance cycles system, light, and dark.',
      tabIndex: 4,
      open: AppNavOpen.settings,
    ),
    AppNavEntry(
      id: 'settings.account',
      menu: 'Settings',
      title: 'Account and security',
      whyItExists:
          'Account controls cover email status, sign-out, and GDPR-style delete with '
          'a grace period.',
      howToUse:
          'Scroll to the account block in Settings. Sign out returns you to launch. '
          'Delete account asks for password confirmation and schedules removal.',
      tabIndex: 4,
      open: AppNavOpen.settings,
    ),

    // ——— Plan ———
    AppNavEntry(
      id: 'plan.home',
      menu: 'Plan',
      title: 'Plan and Plus',
      whyItExists:
          'Plan shows Free vs gudgide Plus, with prices in GBP or NGN for your '
          'corridor.',
      howToUse:
          'Profile → Plan (or Journey / Workspace rescue). Compare Free and Plus and '
          'see how many starter AI credits you have left.',
      tabIndex: 4,
      open: AppNavOpen.plan,
    ),
    if (FeatureFlags.advisors)
      AppNavEntry(
        id: 'plan.advisor',
        menu: 'Plan',
        title: 'Adviser session',
        whyItExists:
            'Some Journey gates and rescue moments need a human adviser — Plan is where '
            'you book that time.',
        howToUse:
            'Open Plan → Adviser session and follow Book adviser. Payment follows your '
            'billing corridor.',
        tabIndex: 4,
        open: AppNavOpen.plan,
      ),

    // ——— Help ———
    AppNavEntry(
      id: 'help.home',
      menu: 'Help',
      title: 'Help & Support',
      whyItExists:
          'Help is the written product manual, FAQ, contact paths, and legal documents.',
      howToUse:
          'Profile → Help. Read How gudgide works, replay Take a tour, check FAQ, or '
          'contact support.',
      tabIndex: 4,
      open: AppNavOpen.help,
    ),
    AppNavEntry(
      id: 'help.tour',
      menu: 'Help',
      title: 'Take a tour',
      whyItExists:
          'The spotlight tour shows each home tab once after onboarding, and you can '
          'replay it any time.',
      howToUse:
          'Help → Take a tour. Follow Next / Back / Skip. Finishing or skipping stops '
          'the automatic nag.',
      tabIndex: 4,
      open: AppNavOpen.tour,
    ),
    AppNavEntry(
      id: 'help.faq',
      menu: 'Help',
      title: 'FAQ',
      whyItExists:
          'Short answers to the questions we hear most: identity, ID types, guide '
          'settings, and payments.',
      howToUse:
          'Help → FAQ. Expand a question to read the answer.',
      tabIndex: 4,
      open: AppNavOpen.help,
    ),
    AppNavEntry(
      id: 'help.contact',
      menu: 'Help',
      title: 'Contact support',
      whyItExists:
          'When FAQ and AI are not enough, feedback and email reach the operators.',
      howToUse:
          'Help → Contact: open Chat, send feedback, or email operators '
          '(team@gudgide.com / staff dashboard).',
      tabIndex: 4,
      open: AppNavOpen.help,
    ),
    AppNavEntry(
      id: 'help.legal_terms',
      menu: 'Help',
      title: 'Terms and Conditions',
      whyItExists:
          'Terms explain how the service operates and your agreement with Recapture.',
      howToUse:
          'Help → Legal → Terms and Conditions.',
      tabIndex: 4,
      open: AppNavOpen.legalTerms,
    ),
    AppNavEntry(
      id: 'help.legal_protection',
      menu: 'Help',
      title: 'Customer Protection',
      whyItExists:
          'Customer Protection covers safeguards, complaints, and your rights in the UK '
          'and Nigeria registrations.',
      howToUse:
          'Help → Legal → Customer Protection.',
      tabIndex: 4,
      open: AppNavOpen.legalProtection,
    ),
    AppNavEntry(
      id: 'help.legal_privacy',
      menu: 'Help',
      title: 'Privacy Policy',
      whyItExists: 'How we collect, use, and erase personal data.',
      howToUse: 'Help → Legal → Privacy Policy.',
      tabIndex: 4,
      open: AppNavOpen.legalPrivacy,
    ),
    AppNavEntry(
      id: 'help.legal_community_rules',
      menu: 'Help',
      title: 'Community Rules',
      whyItExists: 'Rules for chat, reporting, and strikes.',
      howToUse: 'Help → Legal → Community Rules.',
      tabIndex: 4,
      open: AppNavOpen.legalCommunityRules,
    ),
    AppNavEntry(
      id: 'help.rights',
      menu: 'Help',
      title: 'Your data & rights',
      whyItExists:
          'Ask for a copy of your data, correction, erasure, or a human review.',
      howToUse: 'Help → Your data & rights.',
      tabIndex: 4,
      open: AppNavOpen.rightsHub,
    ),
    AppNavEntry(
      id: 'help.rights.request',
      menu: 'Help',
      title: 'Rights request',
      whyItExists: 'Open a formal rights case with a one-month reply target.',
      howToUse: 'Help → Your data & rights → Open a rights request.',
      tabIndex: 4,
      open: AppNavOpen.rightsRequest,
    ),
    AppNavEntry(
      id: 'settings.ai_consent',
      menu: 'Settings',
      title: 'AI guide consent',
      whyItExists: 'Turn the AI guide on or off; withdraws Vertex processing.',
      howToUse: 'Profile → Account → Settings → AI guide.',
      tabIndex: 4,
      open: AppNavOpen.settings,
    ),
    AppNavEntry(
      id: 'settings.ai_app_help',
      menu: 'Settings',
      title: 'AI app help',
      whyItExists:
          'Let every AI persona act for you in the app, or limit guides to advice and deep links.',
      howToUse: 'Profile → Account → Settings → AI app help.',
      tabIndex: 4,
      open: AppNavOpen.settings,
    ),
  ];

  static final Map<String, AppNavEntry> _byId = {
    for (final e in all) e.id: e,
  };

  static AppNavEntry? byId(String id) => _byId[id.trim()];

  static List<String> get ids => all.map((e) => e.id).toList(growable: false);

  /// Menu labels in display order.
  static List<String> get menus {
    final seen = <String>{};
    final out = <String>[];
    for (final e in all) {
      if (seen.add(e.menu)) out.add(e.menu);
    }
    return out;
  }

  static List<AppNavEntry> forMenu(String menu) =>
      all.where((e) => e.menu == menu).toList(growable: false);

  /// Compact payload for AI tools / tests (no Flutter types).
  static List<Map<String, String>> asGuideMaps({String? menu}) {
    final source = menu == null || menu == 'all'
        ? all
        : forMenu(_menuFromTopic(menu));
    return source
        .map(
          (e) => {
            'id': e.id,
            'menu': e.menu,
            'title': e.title,
            'whyItExists': e.whyItExists,
            'howToUse': e.howToUse,
            if (e.tip != null) 'tip': e.tip!,
          },
        )
        .toList(growable: false);
  }

  static String _menuFromTopic(String topic) {
    switch (topic.toLowerCase().trim()) {
      case 'chat':
        return 'Chat';
      case 'discover':
        return 'Discover';
      case 'journey':
        return 'Journey';
      case 'workspace':
        return 'Workspace';
      case 'profile':
        return 'Profile';
      case 'settings':
        return 'Settings';
      case 'plan':
        return 'Plan';
      case 'help':
        return 'Help';
      default:
        return topic;
    }
  }
}
