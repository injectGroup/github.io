/**
 * In-app knowledge the agent can cite — mirrors lib/core/app_nav_catalog.dart.
 * Keep ids and British English copy aligned with the Flutter catalog.
 */

const { ADVISORS_ENABLED, COMPANY_LISTINGS_ENABLED } = require("./featureFlags");

const SECTIONS = [
  {
    id: "chat.home",
    menu: "Chat",
    title: "Community chat",
    whyItExists:
      "Chat is where you ask questions, get GOV.UK facts from the gudgide AI, and learn from other members on the same corridor.",
    howToUse:
      "Open the Chat tab. Finish identity on Profile first (100%) so the room unlocks. Type a question, or mention @gudgide / @ai when you want the guide to reply in the room.",
    tip: "Keep phone numbers and WhatsApp out of chat — we point personalised immigration advice to official sources and regulated advisers.",
  },
  {
    id: "chat.rooms",
    menu: "Chat",
    title: "Journey chat rooms",
    whyItExists:
      "Rooms group people by stage of the move (launchpad, arrival, later life) so advice stays relevant to where you are.",
    howToUse:
      "On Chat, tap the room picker under the header. Choose a UK or Nigeria room that matches your Journey stage range.",
  },
  {
    id: "chat.composer",
    menu: "Chat",
    title: "Message composer",
    whyItExists:
      "The composer is your main way to talk to the community and the AI guide.",
    howToUse:
      "Type at the bottom of Chat and send. Official source links appear as numbered steps under the AI reply when available.",
  },
  {
    id: "chat.citations",
    menu: "Chat",
    title: "Official resources in replies",
    whyItExists:
      "We show allowlisted government and trusted links so you can check facts yourself.",
    howToUse:
      "Under an AI message, open each numbered resource step. In-app Open chips jump to the matching screen in gudgide.",
  },
  {
    id: "discover.home",
    menu: "Discover",
    title: "Discover directory",
    whyItExists:
      "Discover has Near Me (amenities near your address) and Settlement Essentials (national immigration, NHS, safety, consular).",
    howToUse:
      "Open Discover. Set your address, choose Near Me or Essentials, then browse listings.",
  },
  {
    id: "discover.listings",
    menu: "Discover",
    title: "Listings",
    whyItExists: "Listings are directory entries you can open for detail and intros.",
    howToUse: "In Discover → Listings, tap a row to read its details.",
  },
  // Why: Meet & Greet is a partner/venue feature, hidden in v1 (featureFlags.js).
  ...(COMPANY_LISTINGS_ENABLED
    ? [
    {
      id: "discover.meet_greet",
      menu: "Discover",
      title: "Meet & Greet",
      whyItExists:
        "Meet & Greet will offer arrival hospitality later. The waitlist captures interest while venues are coming soon.",
      howToUse: "In Discover → Meet & Greet, join the waitlist or send interest feedback.",
      tip: "This is not a live booking product yet.",
    }
      ]
    : []),
  {
    id: "discover.categories",
    menu: "Discover",
    title: "Categories",
    whyItExists: "Categories help you scan the directory by type.",
    howToUse: "On Discover → Near Me, use the bottom category bar to filter listings.",
  },
  {
    id: "journey.home",
    menu: "Journey",
    title: "Journey overview",
    whyItExists:
      "Journey is your stage-by-stage relocation curriculum tied to pathway and readiness.",
    howToUse: "Open Journey. Read Overview, then work through Stages and tasks.",
  },
  {
    id: "journey.actions",
    menu: "Journey",
    title: "Journey actions",
    whyItExists:
      "Actions let you steer pathway, arrival target, and dossier sharing.",
    howToUse:
      "In Journey → Actions change guide settings, set arrival target, share dossier, or open Plan.",
  },
  {
    id: "journey.stages",
    menu: "Journey",
    title: "Stages and tasks",
    whyItExists:
      "Seven stages from route clarity through arrival and later life. Tasks teach, collect proof, or check your work against official sources.",
    howToUse:
      "Expand a stage under Journey → Stages. Tap a task for companion help, learn content, and submit.",
    tip: "Stages 6–7 are education-only for now.",
  },
  {
    id: "journey.badges",
    menu: "Journey",
    title: "Journey badges",
    whyItExists:
      "Badges make relocation progress visible — Journey milestones (Axis A, “I did it”) and later helpful answers in chat (Axis B, “I help others”). Benefits: momentum, pin-able proof on your Progress Card, and a path to community trust perks.",
    howToUse:
      "Finish Journey stages and verified tasks. Badges appear under Journey → Badges. Open Profile → Progress Card, tap the info (i) on Badges, and pin up to three favourites for your card and chat nametag.",
    tip: "Badges are progress and trust signals inside gudgide — not payments or immigration status.",
  },
  {
    id: "journey.dossier",
    menu: "Journey",
    title: "Share relocation dossier",
    whyItExists:
      "A dossier packages progress for family or partners.",
    howToUse: "From Journey → Actions choose Share dossier, or use Dossiers on Profile.",
  },
  {
    id: "journey.companion",
    menu: "Journey",
    title: "Journey companion",
    whyItExists:
      "Task-aware help inside the worksheet — companion may ask or answer.",
    howToUse:
      "Open any Journey task and message the companion. Learn briefings complete when the companion finishes (or use Finish briefing with confirm). Other tasks use Submit for a check. A completed stage unlocks the next stage.",
  },
  {
    id: "workspace.home",
    menu: "Workspace",
    title: "Workspace",
    whyItExists:
      "Accountability calendar and research notes for Journey deadlines and reading.",
    howToUse:
      "Open Workspace. Switch Day / Week / Month, mark items done, Refresh timeline after changing arrival target.",
  },
  {
    id: "workspace.calendar",
    menu: "Workspace",
    title: "Calendar and streak",
    whyItExists:
      "Calendar mirrors Journey tasks and rule-based lead times; streaks reward consistency.",
    howToUse: "Change month in the header. Tap events on the selected day.",
  },
  {
    id: "workspace.notes",
    menu: "Workspace",
    title: "Smart Notes",
    whyItExists: "Private research scratchpad — Journey chat can save durable research here; paste/save auto-tags topics. Personal details stay (unlike public chat).",
    howToUse: "On Workspace, open Notes. Journey discussion adds research automatically; or paste text and Save.",
  },
  {
    id: "workspace.rescue",
    menu: "Workspace",
    title: "Falling behind / rescue",
    whyItExists: "Surfaces a rescue path when deadlines pile up so you can reset dates.",
    howToUse: "When Falling behind appears, move the dates that slipped and ask the guide to help you re-plan.",
  },
  {
    id: "workspace.day_chat",
    menu: "Workspace",
    title: "Day AI pane",
    whyItExists: "Plan that day’s calendar and notes without leaving Workspace.",
    howToUse: "Select a day and use the day AI pane; confirm proposed changes.",
  },
  {
    id: "workspace.goals",
    menu: "Workspace",
    title: "Goals and check-ins",
    whyItExists:
      "Durable savings and life targets with check-ins — planning only, not immigration advice.",
    howToUse:
      "Open Workspace → Goals. Create a goal with your own strategy. For peer logistics use Chat; for your own immigration case use an IAA-registered adviser.",
  },
  {
    id: "workspace.documents",
    menu: "Workspace",
    title: "Documents vault",
    whyItExists:
      "One digital vault for high-value papers (passport, visa, TB, CAS/CoS, credentials, housing, CV) with pathway segments — same store Journey uploads land in.",
    howToUse:
      "Open Workspace → Documents. Add missing papers, then optionally run Check names and dates (Plus). Shared, Student, Work, and Travel filter one store.",
  },
  {
    id: "profile.home",
    menu: "Profile",
    title: "Profile home",
    whyItExists:
      "Identity hub: photo, completion, Plan, and dossiers — Settings and Help in the Account card at the bottom.",
    howToUse:
      "Open Profile. Scroll to Account for Settings and Help. Open Plan from works cards; share a dossier from Share dossier.",
  },
  {
    id: "profile.identity",
    menu: "Profile",
    title: "Identity documents",
    whyItExists:
      "Community chat and some Discover features need 100% identity to reduce fraud.",
    howToUse:
      "Complete primary UK or Nigeria details (phone, address, ID with photos).",
    tip: "UK: driving licence or passport. Nigeria: NIN and passport.",
  },
  {
    id: "profile.completion",
    menu: "Profile",
    title: "Profile completion",
    whyItExists: "Shows how close you are to unlocking community features.",
    howToUse: "Check Profile completion progress; Edit corridor / guide opens Settings.",
  },
  {
    id: "profile.player_card",
    menu: "Profile",
    title: "Progress Card",
    whyItExists:
      "Progress Card is your milestone hub: level, trust, impact, and pinned badges — so Journey wins and helpful community answers stay visible to you and peers.",
    howToUse:
      "From Profile, tap your photo or Progress Card. Use the badge info (i), pin up to three badges, and check tier unlocks as reputation grows.",
    tip: "Pinned badges show on your card and as a nametag cue in community chat.",
  },
  {
    id: "profile.account",
    menu: "Profile",
    title: "Account",
    whyItExists:
      "Settings and Help sit in a bottom Account card so Plan and dossiers are not duplicated.",
    howToUse: "On Profile, scroll to Account. Tap Settings or Help.",
  },
  {
    id: "settings.home",
    menu: "Settings",
    title: "Settings",
    whyItExists:
      "Guide market, pathway, Journey pin, household, appearance, and account controls.",
    howToUse: "Profile → Account → Settings. Change corridor, pathway, pin, readiness, appearance; sign out or delete account at the bottom.",
  },
  {
    id: "settings.guide",
    menu: "Settings",
    title: "Guide settings",
    whyItExists: "Corridor, pathway, pin, and readiness drive Journey and rooms.",
    howToUse: "Settings → Guide. Changing pathway reseeds Journey stages.",
  },
  {
    id: "settings.profile_fields",
    menu: "Settings",
    title: "Nationality and household",
    whyItExists: "Structured fields keep AI guidance honest about fees and family context.",
    howToUse: "Add nationalities, passport, residence, destination, household in Settings.",
  },
  {
    id: "settings.appearance",
    menu: "Settings",
    title: "Appearance",
    whyItExists: "Light, dark, or system theme.",
    howToUse: "Settings → Appearance cycles the theme.",
  },
  {
    id: "settings.account",
    menu: "Settings",
    title: "Account and security",
    whyItExists: "Email status, sign-out, and account deletion with a grace period.",
    howToUse: "Use the account block at the bottom of Settings.",
  },
  {
    id: "plan.home",
    menu: "Plan",
    title: "Plan and Plus",
    whyItExists: "Free vs gudgide Plus in GBP or NGN, with your remaining AI credits.",
    howToUse: "Profile → Plan. Compare tiers and see how many AI credits you have left.",
  },
  // Why: adviser booking is hidden in v1 (lib/featureFlags.js).
  ...(ADVISORS_ENABLED
    ? [
        {
          id: "plan.advisor",
          menu: "Plan",
          title: "Adviser session",
          whyItExists: "Human adviser booking for Journey gates and rescue moments.",
          howToUse: "Plan → Adviser session → Book adviser.",
        },
      ]
    : []),
  {
    id: "help.home",
    menu: "Help",
    title: "Help & Support",
    whyItExists: "Written product manual, FAQ, contact paths, and legal documents.",
    howToUse: "Profile → Help. Read How gudgide works or Take a tour.",
  },
  {
    id: "help.tour",
    menu: "Help",
    title: "Take a tour",
    whyItExists: "Spotlight walkthrough of each home tab; replay any time.",
    howToUse: "Help → Take a tour.",
  },
  {
    id: "help.faq",
    menu: "Help",
    title: "FAQ",
    whyItExists: "Short answers on identity, ID types, guide settings, and payments.",
    howToUse: "Help → FAQ.",
  },
  {
    id: "help.contact",
    menu: "Help",
    title: "Contact support",
    whyItExists: "Feedback and email when FAQ and AI are not enough.",
    howToUse: "Help → Contact: Chat, feedback, or email operators.",
  },
  {
    id: "help.legal_terms",
    menu: "Help",
    title: "Terms and Conditions",
    whyItExists: "How the service operates and your agreement with Recapture.",
    howToUse: "Help → Legal → Terms and Conditions.",
  },
  {
    id: "help.legal_protection",
    menu: "Help",
    title: "Customer Protection",
    whyItExists: "Safeguards, complaints, and rights in UK and Nigeria registrations.",
    howToUse: "Help → Legal → Customer Protection.",
  },
  {
    id: "help.legal_privacy",
    menu: "Help",
    title: "Privacy Policy",
    whyItExists: "How we collect, use, and erase personal data.",
    howToUse: "Help → Legal → Privacy Policy.",
  },
  {
    id: "help.legal_community_rules",
    menu: "Help",
    title: "Community Rules",
    whyItExists: "Rules for chat, reporting, and strikes.",
    howToUse: "Help → Legal → Community Rules.",
  },
  {
    id: "help.rights",
    menu: "Help",
    title: "Your data & rights",
    whyItExists: "Ask for a copy of your data, correction, erasure, or a human review.",
    howToUse: "Help → Your data & rights.",
  },
  {
    id: "help.rights.request",
    menu: "Help",
    title: "Rights request",
    whyItExists: "Open a formal rights case with a one-month reply target.",
    howToUse: "Help → Your data & rights → Open a rights request.",
  },
  {
    id: "settings.ai_consent",
    menu: "Settings",
    title: "AI guide consent",
    whyItExists: "Turn the AI guide on or off; withdraws Vertex processing.",
    howToUse: "Profile → Account → Settings → AI guide.",
  },
  {
    id: "settings.ai_app_help",
    menu: "Settings",
    title: "AI app help",
    whyItExists:
      "Let every AI persona act for you in the app, or limit guides to advice and deep links.",
    howToUse: "Profile → Account → Settings → AI app help.",
  },
];

const MENU_BY_TOPIC = {
  onboarding: null,
  chat: "Chat",
  discover: "Discover",
  journey: "Journey",
  profile: "Profile",
  workspace: "Workspace",
  settings: "Settings",
  plan: "Plan",
  help: "Help",
  all: null,
};

function getAppGuide(topic) {
  const t = String(topic || "all").toLowerCase();
  if (t === "onboarding") {
    return {
      topic: "onboarding",
      summary:
        "Onboarding order: welcome → location → 18+ → no-VPN → corridor → pathway → readiness → first name → last name → email → password → email OTP → handoff. Stage machine is authoritative; AI narrates Auth outcomes and extracts fields/intents.",
      tips: [
        "Your details are secure — name, email, and password stay private",
        "Password and OTP are never sent to the AI model",
      ],
      appActionIds: ["help.home", "help.tour", "profile.identity"],
    };
  }

  const menu = MENU_BY_TOPIC[t];
  const sections =
    menu == null ? SECTIONS : SECTIONS.filter((s) => s.menu === menu);

  if (menu && sections.length === 1) {
    return { topic: t, ...sections[0] };
  }
  if (menu && sections.length) {
    return {
      topic: t,
      menu,
      summary: `${menu} has ${sections.length} help topics. Use section ids in appActions.`,
      sections,
      appActionIds: sections.map((s) => s.id),
    };
  }

  return {
    topic: "all",
    surfaces: [
      "chat",
      "discover",
      "journey",
      "workspace",
      "profile",
      "settings",
      "plan",
      "help",
    ],
    sections: SECTIONS,
    appActionIds: SECTIONS.map((s) => s.id),
  };
}

/** Valid targets the model may put in appActions[].target */
function listAppActionIds() {
  return SECTIONS.map((s) => s.id);
}

function normalizeAppActions(raw) {
  const allowed = new Set(listAppActionIds());
  const out = [];
  if (!Array.isArray(raw)) return out;
  for (const item of raw) {
    if (!item || typeof item !== "object") continue;
    const target = String(item.target || "").trim();
    if (!allowed.has(target)) continue;
    const section = SECTIONS.find((s) => s.id === target);
    const label = String(item.label || section?.title || target).trim();
    out.push({ target, label });
    if (out.length >= 5) break;
  }
  return out;
}

module.exports = { getAppGuide, listAppActionIds, normalizeAppActions, SECTIONS };
