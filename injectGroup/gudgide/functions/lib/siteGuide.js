/**
 * In-app knowledge the agent can cite — mirrors product IA.
 */
function getAppGuide(topic) {
  const t = String(topic || "").toLowerCase();
  const guide = {
    onboarding: {
      summary:
        "Onboarding order: welcome → location → 18+ → no-VPN → corridor → pathway → readiness → first name → last name → email → password → email OTP → handoff. If email is already registered, Auth tries sign-in with the typed password; wrong password → AI asks for the right password or a different email; new email completes signup. Stage machine is authoritative; AI narrates Auth outcomes and extracts fields/intents.",
      tips: [
        "Your details are secure — name, email, and password stay private",
        "Password and OTP are never sent to the AI model",
        "Use lookup_account_by_email to check whether an address already exists (no secrets returned)",
      ],
    },
    chat: {
      summary:
        "Community chat needs identityLevel 100. General guide answers everyday GOV.UK facts; Agency desk handles bookings, biometrics/TB, meet & greet logistics. Personalised immigration advice escalates to a human.",
      tips: [
        "Do not share phone/WhatsApp/Telegram contacts in chat",
        "VPN must be off to use the app",
      ],
    },
    discover: {
      summary:
        "Discover lists churches, mosques, African grocers, and community groups for UK hubs WC1, EC1, B1, M1, EH1, CF10 plus Nigeria mirror. Meet & Greet is coming soon with waitlist.",
      tips: ["Contact/booking unlocks at 100% identity"],
    },
    journey: {
      summary:
        "Journey tracks pathway milestones and badges after onboarding pathway/readiness selection. Travel-agent (Agency) persona is the Journey hand-off guide.",
      tips: ["Advisor paywall hooks appear on later milestones"],
    },
    profile: {
      summary:
        "Profile completes phone, address, and ID documents to raise identityLevel to 100 for community chat.",
      tips: ["Corridor flag NG|UK stays with the account"],
    },
    workspace: {
      summary:
        "Workspace tab holds the relocation calendar (Journey tasks + rule-based deadlines) and Smart Notes. Chat/Journey Copilot can propose calendar/note changes; Confirm in the app unless the member clearly asked to apply now.",
      tips: [
        "Use list_workspace_summary before editing",
        "propose_workspace_action with userExplicitlyRequested only when the user asked",
        "Personal details are removed from notes before they are saved",
      ],
    },
  };

  if (t && guide[t]) return { topic: t, ...guide[t] };
  return {
    topic: "all",
    surfaces: Object.keys(guide),
    sections: guide,
  };
}

module.exports = { getAppGuide };
