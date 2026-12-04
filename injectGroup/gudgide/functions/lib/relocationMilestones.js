/**
 * Path A logistics + Journey act milestones (Stages 3–7).
 * Why: provisional working windows until the member says booked/done —
 * never invent booked status. Appointment planning + completion proofs —
 * not immigration advice / Path B.
 */

const {
  ACT_MILESTONE_KEYS,
  journeyActContractFor,
} = require("./journeyActContracts");

const BASE_LOGISTICS_IDS = Object.freeze([
  "tb_test",
  "vac_biometrics",
  "visa_interview",
  "flight",
]);

const MILESTONE_IDS = Object.freeze([
  ...new Set([...BASE_LOGISTICS_IDS, ...(ACT_MILESTONE_KEYS || [])]),
]);

const STATUSES = Object.freeze(["provisional", "booked", "done"]);

const STATUS_RANK = Object.freeze({
  provisional: 1,
  booked: 2,
  done: 3,
});

/**
 * @param {unknown} raw
 * @returns {Record<string, { status: string, targetWindow: string, note: string }>}
 */
function sanitizeRelocationMilestones(raw) {
  const out = {};
  if (!raw || typeof raw !== "object" || Array.isArray(raw)) return out;
  for (const id of MILESTONE_IDS) {
    const item = raw[id];
    if (!item || typeof item !== "object" || Array.isArray(item)) continue;
    const status = String(item.status || "")
      .trim()
      .toLowerCase();
    if (!STATUSES.includes(status)) continue;
    const targetWindow = String(item.targetWindow || "")
      .trim()
      .slice(0, 120);
    const note = String(item.note || "")
      .trim()
      .slice(0, 300);
    out[id] = { status, targetWindow, note };
  }
  return out;
}

/**
 * Why: student/worker chat harvests "visa interview" as `visa_interview`, but
 * the Path A ACT that records interview+decision is `visa_decision`
 * (`s3-visa-decision`). Asylum alone owns `visa_interview` as an appointment
 * step. Once decision is booked/done, the provisional interview window is
 * sorted — leave it OPEN and housing cold-opens keep citing Dec windows.
 *
 * @param {Record<string, { status: string, targetWindow: string, note: string }>} milestones
 * @returns {Record<string, { status: string, targetWindow: string, note: string }>}
 */
function cascadeCloseVisaInterviewWithDecision(milestones) {
  const out = { ...milestones };
  const decision = out.visa_decision;
  if (!decision || (decision.status !== "booked" && decision.status !== "done")) {
    return out;
  }
  const interview = out.visa_interview;
  if (interview && (interview.status === "booked" || interview.status === "done")) {
    const cleaned = scrubOpenActionNote(interview.note);
    if (cleaned !== interview.note) {
      out.visa_interview = { ...interview, note: cleaned };
    }
    return out;
  }
  out.visa_interview = {
    status: "done",
    targetWindow: interview?.targetWindow || "",
    note:
      scrubOpenActionNote(interview?.note) ||
      "Closed with visa decision",
  };
  return out;
}

/**
 * Merge extract patch into existing milestones.
 * Why: status may only stay or advance (provisional→booked→done). Downgrades
 * and inventing booked from empty are rejected unless previous was already
 * at least that rank — callers must only pass member-stated upgrades.
 *
 * @param {Record<string, object>} existing
 * @param {unknown} patchRaw
 * @param {{ allowInventBooked?: boolean }} [opts]
 * @returns {Record<string, { status: string, targetWindow: string, note: string }>}
 */
function mergeRelocationMilestones(existing, patchRaw, opts = {}) {
  const allowInventBooked = opts.allowInventBooked === true;
  const base = sanitizeRelocationMilestones(existing);
  const patch = sanitizeRelocationMilestones(patchRaw);
  const out = { ...base };

  for (const [id, next] of Object.entries(patch)) {
    const prev = base[id];
    const nextRank = STATUS_RANK[next.status] || 0;
    const prevRank = prev ? STATUS_RANK[prev.status] || 0 : 0;

    // Why: Path A — model must not invent booked/done without prior state
    // unless the extract is explicitly trusted as member-stated (caller sets
    // allowInventBooked after validating member words). Default: only allow
    // booked/done when advancing from an existing milestone, or provisional.
    if (!prev) {
      if (next.status !== "provisional" && !allowInventBooked) {
        // Soften to provisional so a window is still captured.
        out[id] = {
          status: "provisional",
          targetWindow: next.targetWindow,
          note: next.note,
        };
        continue;
      }
      out[id] = { ...next };
      continue;
    }

    if (nextRank < prevRank) {
      // Keep stronger status; refresh window/note if provided.
      out[id] = {
        status: prev.status,
        targetWindow: next.targetWindow || prev.targetWindow,
        note: next.note || prev.note,
      };
      continue;
    }

    out[id] = {
      status: next.status,
      targetWindow: next.targetWindow || prev.targetWindow,
      note: next.note || prev.note,
    };
  }

  return cascadeCloseVisaInterviewWithDecision(out);
}

/**
 * Plain-text block for the Journey companion system prompt.
 * @param {Record<string, object>|null|undefined} milestones
 * @param {string} [timelineNote]
 * @returns {string}
 */
function formatLogisticsPlanBlock(milestones, timelineNote) {
  // Why: never list a stale provisional visa_interview as OPEN once decision is CLOSED.
  const clean = cascadeCloseVisaInterviewWithDecision(
    sanitizeRelocationMilestones(milestones)
  );
  const openLines = [];
  const closedLines = [];
  for (const id of MILESTONE_IDS) {
    const m = clean[id];
    if (!m) continue;
    const windowBit = m.targetWindow ? ` · window: ${m.targetWindow}` : "";
    const noteBit = m.note ? ` · ${m.note}` : "";
    const line = `- ${id}: ${m.status}${windowBit}${noteBit}`;
    if (m.status === "booked" || m.status === "done") {
      closedLines.push(line);
    } else {
      openLines.push(line);
    }
  }
  const note = String(timelineNote || "").trim();
  if (!openLines.length && !closedLines.length && !note) {
    return "";
  }
  const noteLine = note ? `- timelineNote: ${note.slice(0, 240)}` : "";
  return [
    "WORKING ACT / LOGISTICS PLAN (Path A information — appointment/calendar + settle/career completion proofs; NOT immigration advice or route recommendation):",
    ...(openLines.length
      ? ["OPEN (still need action — bridge only on these):", ...openLines]
      : ["OPEN: (none)"]),
    ...(closedLines.length
      ? [
          "CLOSED (booked/done — do NOT remind, re-ask, or put in landing-cash todos):",
          ...closedLines,
        ]
      : []),
    ...(noteLine ? [noteLine] : []),
    "- Status meanings: provisional = working window; booked = member confirmed an appointment/booking; done = member completed the ACT proof for this step.",
    "- Never invent booked/done. Upgrade only when the member clearly says they booked or finished the required action.",
    "- After tb_test is CLOSED: never remind, re-ask, or bridge about IOM/TB appointments — even if timelineNote or prior chat still mentions a TB test.",
    "- After vac_biometrics is CLOSED: never remind, re-ask, or bridge about visa biometrics / VAC.",
    "- After visa_interview is CLOSED: never remind or bridge about the visa/credibility interview — even if timelineNote still names a December/30 December interview window.",
    "- After visa_decision is CLOSED: never re-ask for the interview/decision outcome, and never bridge on a provisional visa_interview window (decision owns interview+outcome for student/worker routes).",
    "- If tb_test is absent from OPEN above: never say book / schedule / arrange a TB test on this turn.",
    "- If visa_interview is absent from OPEN above (or visa_decision is CLOSED): never say keep an eye on / provisional visa interview window on this turn.",
    "- On s3-landing-cash: NEVER open with TB / VAC / visa-interview reminders when those keys are CLOSED. Focus the step on cash + arrival travel/settle.",
    "- When THIS Journey step's own act milestone is already CLOSED: do not restart instruct-and-wait to book — acknowledge, finish only remaining unique work for that step, or stageComplete.",
  ].join("\n");
}

/**
 * Milestone keys whose Journey act steps are already verified — never reopen.
 * @param {string[]|Iterable<string>|null|undefined} verifiedTaskIds
 * @returns {Set<string>}
 */
function closedMilestoneKeysForVerifiedActTasks(verifiedTaskIds) {
  const closed = new Set();
  const ids = verifiedTaskIds
    ? Array.isArray(verifiedTaskIds)
      ? verifiedTaskIds
      : [...verifiedTaskIds]
    : [];
  for (const taskId of ids) {
    const contract = journeyActContractFor(taskId);
    if (contract?.milestoneKey) closed.add(contract.milestoneKey);
  }
  return closed;
}

/**
 * Best-effort provisional milestones from free-text timeline (user digest).
 * @param {string} digest
 * @param {Record<string, object>} existing
 * @param {{ verifiedActTaskIds?: string[] }} [opts]
 * @returns {Record<string, object>}
 */
function heuristicMilestonesFromText(digest, existing = {}, opts = {}) {
  const base = sanitizeRelocationMilestones(existing);
  const closedKeys = closedMilestoneKeysForVerifiedActTasks(
    opts.verifiedActTaskIds
  );
  // Why: s3-visa-decision closes visa_decision; early digest still says
  // "visa interview" and must not reopen the logistics key.
  if (closedKeys.has("visa_decision")) {
    closedKeys.add("visa_interview");
  }
  const userBlob = String(digest || "")
    .split("\n")
    .filter((l) => /\]\s*user:/i.test(l))
    .map((l) => l.replace(/^\[.*?\]\s*user:\s*/i, ""))
    .join("\n");
  if (!userBlob.trim()) return base;

  const windowMatch =
    userBlob.match(
      /\b((?:early|mid|late)?\s*(?:january|february|march|april|may|june|july|august|september|october|november|december)\s*\d{0,4})\b/i
    ) ||
    userBlob.match(/\b((?:one|1)\s+month|\d+\s+weeks?)\b/i);
  const window = windowMatch ? windowMatch[1].trim().slice(0, 120) : "";

  const setProvisional = (id, note) => {
    // Why: verified TB/VAC/visa-decision steps must stay CLOSED — digest still mentions them.
    if (closedKeys.has(id)) return;
    if (base[id] && base[id].status !== "provisional") return;
    if (base[id]?.targetWindow && !window) return;
    base[id] = {
      status: "provisional",
      targetWindow: window || base[id]?.targetWindow || "",
      note: note || base[id]?.note || "",
    };
  };

  if (/\bTB\s*test\b/i.test(userBlob)) {
    setProvisional("tb_test", "Mentioned in Journey chat");
  }
  if (/\b(?:VAC|biometric(?:s)?)\b/i.test(userBlob)) {
    setProvisional("vac_biometrics", "Mentioned in Journey chat");
  }
  if (/\bvisa\s+interview\b|\bcredibility\s+interview\b/i.test(userBlob)) {
    setProvisional("visa_interview", "Mentioned in Journey chat");
  }
  if (/\bflight\b|\bflying\b|\bbook(?:ed|ing)?\s+(?:a\s+)?flight\b/i.test(userBlob)) {
    setProvisional("flight", "Mentioned in Journey chat");
  }

  return cascadeCloseVisaInterviewWithDecision(base);
}

/**
 * Close act milestones when their Journey task is already verified.
 * Why: Finish briefing / older verifies could leave tb_test / vac_biometrics
 * provisional, so later cold-opens kept re-reminding. Verified step = sorted.
 *
 * @param {Record<string, object>|null|undefined} existing
 * @param {string[]|Iterable<string>} verifiedTaskIds
 * @returns {{ milestones: Record<string, object>, changed: boolean }}
 */
/**
 * Why: stale "Awaiting booking…" notes on CLOSED milestones still nudge the
 * companion to re-remind TB/VAC even when status is done.
 * @param {string} note
 * @returns {string}
 */
function scrubOpenActionNote(note) {
  const raw = String(note || "").trim();
  if (!raw) return "";
  if (/\b(awaiting|still\s+need|book(?:ing)?\s+(?:soon|now|window)|not\s+yet\s+booked)\b/i.test(raw)) {
    return "Closed when Journey step verified";
  }
  return raw.slice(0, 300);
}

function closeMilestonesForVerifiedActTasks(existing, verifiedTaskIds) {
  const before = sanitizeRelocationMilestones(existing);
  let out = { ...before };
  let changed = false;
  const ids = verifiedTaskIds
    ? Array.isArray(verifiedTaskIds)
      ? verifiedTaskIds
      : [...verifiedTaskIds]
    : [];
  for (const taskId of ids) {
    const contract = journeyActContractFor(taskId);
    if (!contract) continue;
    const key = contract.milestoneKey;
    const prev = out[key];
    if (prev && (prev.status === "booked" || prev.status === "done")) {
      const cleaned = scrubOpenActionNote(prev.note);
      if (cleaned !== prev.note) {
        out[key] = { ...prev, note: cleaned };
        changed = true;
      }
      continue;
    }
    out[key] = {
      status: "done",
      targetWindow: prev?.targetWindow || "",
      note: scrubOpenActionNote(prev?.note) || "Closed when Journey step verified",
    };
    changed = true;
  }
  out = cascadeCloseVisaInterviewWithDecision(out);
  if (JSON.stringify(out) !== JSON.stringify(before)) {
    changed = true;
  }
  return { milestones: out, changed };
}

/**
 * Deterministic scrub: remove book-TB / VAC / visa-interview nag sentences from
 * Journey companion replies when those milestones are already CLOSED and the
 * current task is not that appointment step.
 *
 * Why: the model still invents IOM/TB bridges on FX/money steps even when
 * WORKING LOGISTICS PLAN lists tb_test as CLOSED — and keeps citing provisional
 * visa-interview windows on housing after visa_decision is CLOSED.
 *
 * @param {string} text
 * @param {{ milestones?: object, journeyTaskId?: string }} opts
 * @returns {string}
 */
function scrubClosedLogisticsReminders(text, opts = {}) {
  const raw = String(text || "");
  if (!raw.trim()) return raw;
  const taskId = String(opts.journeyTaskId || "").trim();
  const clean = cascadeCloseVisaInterviewWithDecision(
    sanitizeRelocationMilestones(opts.milestones)
  );
  const isClosed = (key) => {
    const m = clean[key];
    return Boolean(m && (m.status === "booked" || m.status === "done"));
  };
  const tbClosed = isClosed("tb_test") && taskId !== "s3-tb-test";
  const vacClosed =
    isClosed("vac_biometrics") &&
    taskId !== "s3-ng-visa-appointment" &&
    taskId !== "s3-family-ihs" &&
    taskId !== "s3-visitors-border";
  // Why: student/worker interview is owned by visa_decision; asylum step alone
  // may still talk about booking an interview appointment.
  const interviewClosed =
    (isClosed("visa_interview") || isClosed("visa_decision")) &&
    taskId !== "s3-asylum-interview" &&
    taskId !== "s3-visa-decision";
  if (!tbClosed && !vacClosed && !interviewClosed) return raw;

  const dropSentence = (sentence) => {
    const s = String(sentence || "");
    if (!s.trim()) return false;
    if (
      tbClosed &&
      /\b(?:IOM|TB\s*tests?|tuberculosis)\b/i.test(s) &&
      /\b(?:book|booking|appoint(?:ment)?|slot|clinic|watchful|keep\s+an?\s+eye|remind|schedule|arrange)\b/i.test(
        s
      )
    ) {
      return true;
    }
    if (
      vacClosed &&
      /\b(?:VAC|visa\s+(?:application\s+)?cent(?:re|er)|biometric(?:s)?)\b/i.test(
        s
      ) &&
      /\b(?:book|booking|appoint(?:ment)?|slot|watchful|keep\s+an?\s+eye|remind|schedule|arrange)\b/i.test(
        s
      )
    ) {
      return true;
    }
    if (
      interviewClosed &&
      /\b(?:visa|credibility)\s+interview\b/i.test(s) &&
      /\b(?:provisional|window|keep(?:ing)?\s+an?\s+eye|watchful|book|booking|appoint(?:ment)?|slot|remind|schedule|arrange|upcoming|awaiting)\b/i.test(
        s
      )
    ) {
      return true;
    }
    return false;
  };

  const scrubChunk = (chunk) => {
    const parts = String(chunk || "").split(/(?<=[.!?])\s+/);
    return parts.filter((p) => !dropSentence(p)).join(" ").trim();
  };

  const paragraphs = raw.split(/\n{2,}/);
  const next = paragraphs
    .map((p) => scrubChunk(p))
    .filter((p) => p.length > 0);
  const out = next.join("\n\n").trim();
  return out || raw.trim();
}

module.exports = {
  MILESTONE_IDS,
  STATUSES,
  sanitizeRelocationMilestones,
  mergeRelocationMilestones,
  cascadeCloseVisaInterviewWithDecision,
  formatLogisticsPlanBlock,
  heuristicMilestonesFromText,
  closeMilestonesForVerifiedActTasks,
  closedMilestoneKeysForVerifiedActTasks,
  scrubClosedLogisticsReminders,
};
