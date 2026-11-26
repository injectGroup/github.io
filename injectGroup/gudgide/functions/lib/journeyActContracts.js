/**
 * Phase 1 Stage 3 act-loop contracts (no new JourneyTaskKind).
 * Keep in sync with lib/features/journey/journey_act_contracts.dart.
 */

const JOURNEY_ACT_CONTRACTS = Object.freeze({
  "s3-tb-test": Object.freeze({
    taskId: "s3-tb-test",
    milestoneKey: "tb_test",
    command:
      "Book at an approved clinic (or confirm you do not need a TB test); reply here with the appointment date and time, or say you are not required.",
    proofHint: "appointment date/time, or not-required confirmation",
  }),
  "s3-flights-book": Object.freeze({
    taskId: "s3-flights-book",
    milestoneKey: "flight",
    command:
      "Book or hold your flight; reply here with the travel date or booking reference.",
    proofHint: "travel date or booking reference",
  }),
  "s3-ng-visa-appointment": Object.freeze({
    taskId: "s3-ng-visa-appointment",
    milestoneKey: "vac_biometrics",
    command:
      "Book your biometrics appointment on the official site; reply here with the date and time.",
    proofHint: "appointment date/time",
  }),
  "s3-asylum-interview": Object.freeze({
    taskId: "s3-asylum-interview",
    milestoneKey: "visa_interview",
    command:
      "When you have a screening or interview date, reply here with the date and time so it can go on your calendar.",
    proofHint: "interview/screening date/time",
  }),
  "s3-family-ihs": Object.freeze({
    taskId: "s3-family-ihs",
    milestoneKey: "vac_biometrics",
    command:
      "Complete IHS and book biometrics on the official flow; reply here with the biometrics date and time.",
    proofHint: "biometrics date/time",
  }),
  "s3-visitors-border": Object.freeze({
    taskId: "s3-visitors-border",
    milestoneKey: "vac_biometrics",
    command:
      "If biometrics is required for your visit, book on the official site and reply here with the date and time.",
    proofHint: "biometrics date/time, or not-required confirmation",
  }),
});

/**
 * @param {string|null|undefined} taskId
 * @returns {{ taskId: string, milestoneKey: string, command: string, proofHint: string }|null}
 */
function journeyActContractFor(taskId) {
  const id = String(taskId || "").trim();
  if (!id) return null;
  return JOURNEY_ACT_CONTRACTS[id] || null;
}

/**
 * @param {string|null|undefined} status
 * @returns {boolean}
 */
function journeyActMilestoneSatisfied(status) {
  const s = String(status || "")
    .trim()
    .toLowerCase();
  return s === "booked" || s === "done";
}

/**
 * Member clearly stated a booking date/ref or not-required for an act step.
 * Used to set allowInventBooked when merging relocationMilestones.
 * @param {string} message
 * @param {string|null|undefined} taskId
 * @returns {boolean}
 */
function memberStatedActBooking(message, taskId) {
  const text = String(message || "");
  if (!text.trim()) return false;
  const contract = journeyActContractFor(taskId);
  if (!contract) return false;

  if (
    /\b(?:do not|don't|dont)\s+need\b/i.test(text) ||
    /\bnot\s+required\b/i.test(text) ||
    /\bexempt\b/i.test(text) ||
    /\bno\s+TB\s+test\s+(?:needed|required)\b/i.test(text) ||
    /\bno\s+biometrics?\s+(?:needed|required)\b/i.test(text)
  ) {
    return (
      contract.milestoneKey === "tb_test" ||
      contract.milestoneKey === "vac_biometrics"
    );
  }

  if (
    /\b(?:i\s+)?(?:have\s+)?booked\b/i.test(text) ||
    /\bappointment\s+(?:is|on|at)\b/i.test(text) ||
    /\b(?:flying|flight)\s+on\b/i.test(text) ||
    /\bbooking\s+(?:ref|reference|code)\b/i.test(text) ||
    /\bconfirmation\s+(?:number|code|ref)\b/i.test(text)
  ) {
    return true;
  }

  // Date-like reply after instruct (e.g. "15 December 2026 at 10am")
  if (
    /\b\d{1,2}[\/\-]\d{1,2}([\/\-]\d{2,4})?\b/.test(text) ||
    /\b(?:jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|jun(?:e)?|jul(?:y)?|aug(?:ust)?|sep(?:t(?:ember)?)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)\s+\d{1,2}/i.test(
      text
    )
  ) {
    return true;
  }

  return false;
}

/**
 * Force stageComplete false when act gate not satisfied.
 * @param {{ stageComplete?: boolean, extract?: object|null }} agent
 * @param {{ taskId?: string|null, milestones?: object|null }} opts
 * @returns {{ stageComplete: boolean, gated: boolean }}
 */
function applyJourneyActCompletionGate(agent, opts = {}) {
  const contract = journeyActContractFor(opts.taskId);
  if (!contract) {
    return {
      stageComplete: Boolean(agent?.stageComplete),
      gated: false,
    };
  }
  const milestones =
    opts.milestones && typeof opts.milestones === "object"
      ? opts.milestones
      : {};
  const extractMs =
    agent?.extract &&
    typeof agent.extract === "object" &&
    agent.extract.relocationMilestones &&
    typeof agent.extract.relocationMilestones === "object"
      ? agent.extract.relocationMilestones
      : {};
  const fromUser = milestones[contract.milestoneKey];
  const fromExtract = extractMs[contract.milestoneKey];
  const status =
    (fromExtract && fromExtract.status) ||
    (fromUser && fromUser.status) ||
    "";
  if (journeyActMilestoneSatisfied(status)) {
    return {
      stageComplete: Boolean(agent?.stageComplete),
      gated: false,
    };
  }
  return { stageComplete: false, gated: true };
}

module.exports = {
  JOURNEY_ACT_CONTRACTS,
  journeyActContractFor,
  journeyActMilestoneSatisfied,
  memberStatedActBooking,
  applyJourneyActCompletionGate,
};
