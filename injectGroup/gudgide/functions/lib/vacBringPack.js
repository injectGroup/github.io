/**
 * Deterministic VAC / biometrics bring-pack helpers.
 *
 * Why: the model often closes on the appointment date with a partial prose list
 * (passport + letter + UKVI checklist) and skips the TB certificate — even after
 * earlier TB coaching. Members also need tickable checklist[] items in the UI,
 * not only Resources links.
 */

const { memberStatedActBooking } = require("./journeyActContracts");
const { sanitizeRelocationMilestones } = require("./relocationMilestones");

const VAC_BIOMETRICS_TASK_ID = "s3-ng-visa-appointment";

const BASE_BRING_PACK = Object.freeze([
  "Original passport",
  "Printed appointment confirmation letter",
  "UKVI document checklist / supporting papers for your pathway",
]);

const TB_BRING_ITEM = "TB certificate (chest X-ray clearance)";

/**
 * @param {unknown} milestones
 * @param {string} key
 * @returns {{ status: string, targetWindow: string, note: string }|null}
 */
function milestoneEntry(milestones, key) {
  if (!key) return null;
  const clean = sanitizeRelocationMilestones(milestones);
  return clean[key] || null;
}

/**
 * True when the member clearly waived TB for this route.
 * @param {string} blob
 * @returns {boolean}
 */
function tbExplicitlyWaived(blob) {
  const t = String(blob || "");
  return (
    /\b(?:TB|tuberculosis)\b.{0,48}(?:not\s+required|not\s+needed|waived|exempt)/i.test(
      t
    ) ||
    /\b(?:do\s+not|don't|dont)\s+need\s+(?:a\s+)?(?:TB|tuberculosis)\b/i.test(
      t
    ) ||
    /\bno\s+(?:TB|tuberculosis)\s+(?:test|certificate)\s+(?:needed|required)\b/i.test(
      t
    )
  );
}

/**
 * Whether the VAC bring-pack must include the TB certificate.
 *
 * Default for s3-ng-visa-appointment is include, unless clearly waived —
 * this task is the Nigerian→UK biometrics step where TB usually applies.
 *
 * @param {{
 *   milestones?: object|null,
 *   userMessage?: string,
 *   priorAnswers?: string,
 *   replyText?: string,
 * }} opts
 * @returns {boolean}
 */
function tbCertificateRequired(opts = {}) {
  const blob = [
    opts.userMessage,
    opts.priorAnswers,
    opts.replyText,
  ]
    .map((s) => String(s || ""))
    .join("\n");
  if (tbExplicitlyWaived(blob)) return false;

  const tb = milestoneEntry(opts.milestones, "tb_test");
  if (tb) {
    const note = String(tb.note || "");
    if (tbExplicitlyWaived(note) || /\bnot\s+required\b/i.test(note)) {
      return false;
    }
    if (
      tb.status === "booked" ||
      tb.status === "done" ||
      tb.status === "provisional"
    ) {
      return true;
    }
  }

  if (/\b(?:TB|tuberculosis)\b/i.test(blob)) return true;

  // Why: NG VAC task — omit only on explicit waiver above.
  return true;
}

/**
 * Canonical bring-pack labels for the tickable checklist UI.
 * @param {{ includeTb?: boolean }} opts
 * @returns {string[]}
 */
function vacBringPackItems(opts = {}) {
  const items = [...BASE_BRING_PACK];
  if (opts.includeTb !== false) {
    items.push(TB_BRING_ITEM);
  }
  return items;
}

/**
 * Member said the papers / pack are ready.
 * @param {string} message
 * @returns {boolean}
 */
function memberConfirmedPackReady(message) {
  const t = String(message || "").trim();
  if (!t) return false;
  return (
    /\b(?:pack|papers?|documents?|docs?|bring[- ]?pack)\b.{0,40}\bready\b/i.test(
      t
    ) ||
    /\bready\b.{0,40}\b(?:pack|papers?|documents?|docs?)\b/i.test(t) ||
    /\b(?:all|everything)\s+(?:is\s+)?(?:ready|packed|prepared|sorted)\b/i.test(
      t
    ) ||
    /\bi\s+have\s+(?:all|everything|them|those)\b/i.test(t) ||
    /\bticked\b.{0,24}\b(?:all|each|every)\b/i.test(t)
  );
}

/**
 * Merge required pack labels into the model checklist (order-preserving).
 * @param {unknown} existing
 * @param {string[]} required
 * @returns {string[]}
 */
function mergeBringPackChecklist(existing, required) {
  const out = [];
  const seen = new Set();
  const push = (raw) => {
    const s = String(raw || "").trim();
    if (!s) return;
    const key = s.toLowerCase();
    if (seen.has(key)) return;
    seen.add(key);
    out.push(s);
  };
  for (const item of required) push(item);
  if (Array.isArray(existing)) {
    for (const item of existing) push(item);
  }
  return out.slice(0, 8);
}

/**
 * True when reply / extract / user turn means we must surface the pack now.
 * @param {{
 *   text?: string,
 *   stageComplete?: boolean,
 *   userMessage?: string,
 *   extract?: object|null,
 * }} opts
 * @returns {boolean}
 */
function shouldEnsureVacBringPack(opts = {}) {
  const text = String(opts.text || "");
  if (opts.stageComplete) return true;
  if (memberStatedActBooking(opts.userMessage)) return true;
  if (
    /\b(?:passport|bring|appointment confirmation|document checklist|TB certificate)\b/i.test(
      text
    )
  ) {
    return true;
  }
  const extract = opts.extract && typeof opts.extract === "object" ? opts.extract : null;
  const ms =
    extract?.relocationMilestones &&
    typeof extract.relocationMilestones === "object"
      ? extract.relocationMilestones
      : null;
  const vac = ms?.vac_biometrics;
  if (
    vac &&
    (vac.status === "booked" || vac.status === "done" || vac.status === "provisional")
  ) {
    return true;
  }
  return false;
}

/**
 * Soften premature "briefing complete" copy when we reopen the pack gate.
 * @param {string} text
 * @returns {string}
 */
function stripPrematureBriefingComplete(text) {
  return String(text || "")
    .replace(
      /\s*This briefing is complete[^.?!]*[.?!]/gi,
      " "
    )
    .replace(
      /\s*you are ready for the next step[.?!]/gi,
      " "
    )
    .replace(/\s{2,}/g, " ")
    .trim();
}

/**
 * Ensure TB is named in prose when the pack list is present.
 * @param {string} text
 * @param {boolean} includeTb
 * @returns {string}
 */
function ensureTbMentionedInText(text, includeTb) {
  let out = String(text || "").trim();
  if (!includeTb) return out;
  if (/\bTB\b/i.test(out)) return out;
  if (!/\bpassport\b/i.test(out)) {
    return `${out}${out.endsWith(".") ? "" : "."} Bring your TB certificate as well — tick each document below.`.trim();
  }
  // Insert TB next to the common three-item prose list when present.
  if (
    /\bUKVI document checklist\b/i.test(out) &&
    !/\bTB certificate\b/i.test(out)
  ) {
    return out.replace(
      /\bUKVI document checklist([^.]*)/i,
      "UKVI document checklist$1, and your TB certificate"
    );
  }
  return `${out}${out.endsWith(".") ? "" : "."} Remember your TB certificate too — tick each document below when you have it.`;
}

/**
 * Repair a VAC companion reply: full checklist, TB when required, no early close.
 *
 * @param {{
 *   journeyTaskId?: string|null,
 *   text?: string,
 *   checklist?: unknown,
 *   stageComplete?: boolean,
 *   extract?: object|null,
 *   relocationMilestones?: object|null,
 *   userMessage?: string,
 *   priorAnswers?: string,
 * }} opts
 * @returns {{
 *   text: string,
 *   checklist: string[],
 *   stageComplete: boolean,
 *   repaired: boolean,
 *   includeTb: boolean,
 * }}
 */
function repairVacBringPackReply(opts = {}) {
  const taskId = String(opts.journeyTaskId || "");
  const baseText = String(opts.text || "");
  const baseChecklist = Array.isArray(opts.checklist) ? opts.checklist : [];
  let stageComplete = Boolean(opts.stageComplete);

  if (taskId !== VAC_BIOMETRICS_TASK_ID) {
    return {
      text: baseText,
      checklist: baseChecklist.slice(0, 8),
      stageComplete,
      repaired: false,
      includeTb: false,
    };
  }

  const includeTb = tbCertificateRequired({
    milestones: opts.relocationMilestones,
    userMessage: opts.userMessage,
    priorAnswers: opts.priorAnswers,
    replyText: baseText,
  });

  if (
    !shouldEnsureVacBringPack({
      text: baseText,
      stageComplete,
      userMessage: opts.userMessage,
      extract: opts.extract,
    })
  ) {
    return {
      text: baseText,
      checklist: baseChecklist.slice(0, 8),
      stageComplete,
      repaired: false,
      includeTb,
    };
  }

  const required = vacBringPackItems({ includeTb });
  const checklist = mergeBringPackChecklist(baseChecklist, required);
  let text = ensureTbMentionedInText(baseText, includeTb);

  const packReady = memberConfirmedPackReady(opts.userMessage);
  // Why: date alone must not finish the briefing — pack readiness is the gate.
  if (stageComplete && !packReady) {
    stageComplete = false;
    text = stripPrematureBriefingComplete(text);
    if (!/tick each|confirm.{0,24}ready|pack is ready/i.test(text)) {
      text = `${text}${text.endsWith(".") ? "" : "."} Tick each document below and reply here when that pack is ready — then we will calendar the appointment and set a reminder.`;
    }
  } else if (!packReady && !/tick each|confirm.{0,24}ready|pack is ready/i.test(text)) {
    // After a new date / pack list, always invite the tickable confirm.
    if (memberStatedActBooking(opts.userMessage) || /\bpassport\b/i.test(text)) {
      text = `${text}${text.endsWith(".") ? "" : "."} Tick each document below and reply here when that pack is ready.`;
    }
  }

  return {
    text: text.trim(),
    checklist,
    stageComplete,
    repaired: true,
    includeTb,
  };
}

module.exports = {
  VAC_BIOMETRICS_TASK_ID,
  BASE_BRING_PACK,
  TB_BRING_ITEM,
  tbCertificateRequired,
  vacBringPackItems,
  memberConfirmedPackReady,
  mergeBringPackChecklist,
  shouldEnsureVacBringPack,
  repairVacBringPackReply,
};
