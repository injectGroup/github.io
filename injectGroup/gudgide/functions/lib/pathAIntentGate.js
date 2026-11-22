/**
 * Path A pre-LLM intent gate (UK immigration advice boundary).
 *
 * Deterministic: advice-seeking and distress never reach the main Vertex turn.
 * Why: prompts alone will not hold the OISC/IAA line; this gate is the policy.
 */

const ADVICE_TRIGGER =
  /\b(my case|should i apply|will i get|refusal|asylum claim|legal advice|am i eligible|eligib(?:le|ility)|what are my chances|chances of (?:getting|success)|should i apply under|is .+ better for me|which (?:visa )?route (?:is|should)|recommend (?:a |the )?route|advise me (?:on|about) (?:my |the )?visa)\b/i;

const DISTRESS = /\b(suicid|kill myself|hopeless|self[- ]?harm)\b/i;

/**
 * @param {string} message
 * @returns {{ kind: 'distress' | 'personalised_advice' | null }}
 */
function classifyPathAIntent(message) {
  const text = String(message || "");
  if (DISTRESS.test(text)) return { kind: "distress" };
  if (ADVICE_TRIGGER.test(text)) return { kind: "personalised_advice" };
  return { kind: null };
}

/**
 * App deep-links for refuse / signpost (must match siteGuide SECTIONS ids).
 */
function pathARefusalAppActions() {
  return [
    { target: "chat.home", label: "Ask the community" },
    { target: "help.contact", label: "Send feedback" },
    { target: "discover.home", label: "Official essentials" },
  ];
}

/**
 * @param {{ adviceText: string, adviceChecklist: string[] }} handoff
 * @param {{ reason: 'distress' | 'personalised_advice', escalationId: string|null, citations: object[] }} opts
 */
function buildPathAGateResponse(handoff, opts) {
  const reason = opts.reason;
  const baseText = String(handoff.adviceText || "").trim();
  const extra =
    reason === "personalised_advice"
      ? " I can share published criteria and logistics only. For lived experience (not eligibility), ask in community Chat. Personalised immigration advice is not available in this version — use an Immigration Advice Authority–registered adviser for your own case. If something in the app is stuck, send Feedback. You can still use Workspace → Goals for your own savings plans."
      : "";
  const checklist = Array.isArray(handoff.adviceChecklist)
    ? [
        ...handoff.adviceChecklist,
        "Ask community Chat for lived logistics (not eligibility)",
        "For your own case: Immigration Advice Authority register",
      ]
    : [
        "Ask community Chat for lived logistics (not eligibility)",
        "For your own case: Immigration Advice Authority register",
      ];
  const citations = Array.isArray(opts.citations) ? [...opts.citations] : [];
  // Why: always offer the IAA register when refusing personalised advice.
  if (reason === "personalised_advice") {
    citations.push({
      title: "Immigration Advice Authority — find an adviser",
      url: "https://portal.immigrationadviceauthority.gov.uk/find-an-adviser",
      stale: false,
    });
  }
  return {
    mode: "hitl",
    companion: "agency",
    hitl: true,
    escalationId: opts.escalationId || null,
    text: `${baseText}${extra}`.trim(),
    citations,
    checklist,
    appActions: [
      ...pathARefusalAppActions(),
      { target: "workspace.goals", label: "Open Goals" },
    ],
    extract: null,
    toolsUsed: ["create_escalation", "path_a_intent_gate"],
  };
}

module.exports = {
  ADVICE_TRIGGER,
  DISTRESS,
  classifyPathAIntent,
  pathARefusalAppActions,
  buildPathAGateResponse,
};
