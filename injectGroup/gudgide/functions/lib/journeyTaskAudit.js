/**
 * Journey Submit-for-a-check audit policy.
 *
 * Why: members submit completion evidence (credit steps, CV notes, tax codes).
 * Freezing those as "personalised immigration advice" strands them behind an
 * IAA pause. Chat already owns Path A intent gating — Journey audit must only
 * freeze when the *task* is immigration-sensitive AND the text asks for
 * personalised advice, and even then the copy must leave a clear resubmit path.
 */

const { classifyPathAIntent } = require("./pathAIntentGate");

/**
 * Settlement / career / wealth / education deliverables — never freeze.
 * @param {{ taskId?: string, title?: string }} opts
 * @returns {boolean}
 */
function isImmigrationSensitiveJourneyTask(opts = {}) {
  const id = String(opts.taskId || "")
    .trim()
    .toLowerCase();
  const title = String(opts.title || "")
    .trim()
    .toLowerCase();

  // Stages 4–7: settle, career, education, wealth — completion evidence only.
  if (/^s[4567]-/.test(id)) return false;

  // Explicit non-immigration titles (shared / legacy ids).
  if (
    /\b(credit|tax code|cv|linkedin|career|bank account|council tax|side[- ]?hustle|wealth|invest|gp registration|nhs)\b/.test(
      title
    )
  ) {
    return false;
  }

  // Stages 1–3 default to immigration-sensitive (visa, TB, VAC, filing, housing prep).
  if (/^s[123]-/.test(id)) return true;

  return /\b(visa|biometrics|asylum|immigration|cas|cos|ukvi|tb test|vac|right to rent)\b/.test(
    title
  );
}

/**
 * @param {{
 *   taskId?: string,
 *   title?: string,
 *   kind?: string,
 *   submissionText?: string,
 *   attachedFileUrl?: string,
 *   advisorsEnabled?: boolean,
 * }} input
 * @returns {{ verified: boolean, freeze: boolean, feedback: string, reason: string }}
 */
function evaluateJourneyTaskAudit(input = {}) {
  const title = String(input.title || "").trim();
  const kind = String(input.kind || "").trim();
  const submissionText = String(input.submissionText || "").trim();
  const attachedFileUrl = String(input.attachedFileUrl || "").trim();
  const advisorsEnabled = input.advisorsEnabled === true;

  const sensitive = isImmigrationSensitiveJourneyTask({
    taskId: input.taskId,
    title,
  });
  const intent = classifyPathAIntent(submissionText);

  if (sensitive && intent.kind === "personalised_advice") {
    // Why: never say "automation is paused" without a resubmit path — that is
    // what stranded credit-score members when the detector misfired.
    const adviserLine = advisorsEnabled
      ? "For your own case, book an advisor checkpoint or use Help. "
      : "For your own case, use an adviser regulated by the Immigration Advice Authority. ";
    return {
      verified: false,
      freeze: true,
      reason: "personalised_advice",
      feedback:
        "This reads like a personal immigration question rather than what you completed for this step. " +
        "Rewrite as what you did (dates, documents, bookings), then Submit for a check again. " +
        adviserLine +
        "General GOV.UK facts remain available in Chat.",
    };
  }

  const thin =
    kind !== "calculator" &&
    kind !== "learn" &&
    submissionText.length < 12 &&
    !attachedFileUrl;
  if (thin) {
    return {
      verified: false,
      freeze: false,
      reason: "thin",
      feedback:
        "Add more detail or an attachment, then submit again for verification.",
    };
  }

  return {
    verified: true,
    freeze: false,
    reason: "ok",
    feedback: attachedFileUrl
      ? "Verified. Attachment recorded in your Relocation vault."
      : "Verified.",
  };
}

module.exports = {
  isImmigrationSensitiveJourneyTask,
  evaluateJourneyTaskAudit,
};
