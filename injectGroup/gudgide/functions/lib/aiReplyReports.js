/**
 * Member reports on AI guide replies (Apple guideline 1.2 covers AI-generated
 * content: people must be able to flag an offensive or harmful reply).
 *
 * Why: guide replies in the personal transcript are not stored as chat-room
 * messages, so they cannot go through `reportChatMessage`. The reporter sends
 * the reply text and the team reads it from the staff queue (`escalations`).
 */
const { createHash } = require("crypto");

const AI_REPLY_TEXT_MAX = 2000;
const AI_REPLY_NOTE_MAX = 500;

/** Reasons offered in the app. Trigger names follow the staff queue. */
const AI_REPLY_REASONS = Object.freeze({
  inaccurate: "advice.unverified",
  unsafe: "safety.harmful",
  offensive: "health.harassment",
  other: "ai.other",
});

/**
 * @param {{data: unknown, reporterUid: string}} input
 * @returns {{ok: true, value: object} | {ok: false, error: string}}
 */
function parseAiReplyReport({ data, reporterUid }) {
  const payload = data && typeof data === "object" ? data : {};
  const reason = String(payload.reason || "").trim();
  const replyText = String(payload.replyText || "").trim().slice(0, AI_REPLY_TEXT_MAX);
  const note = String(payload.note || "").trim().slice(0, AI_REPLY_NOTE_MAX);

  if (!reporterUid) return { ok: false, error: "sign_in_required" };
  if (!Object.prototype.hasOwnProperty.call(AI_REPLY_REASONS, reason)) {
    return { ok: false, error: "reason_not_reportable" };
  }
  if (!replyText) return { ok: false, error: "reply_text_required" };

  return {
    ok: true,
    value: {
      reason,
      trigger: AI_REPLY_REASONS[reason],
      replyText,
      note,
      reporterUid,
    },
  };
}

/**
 * The id hashes the reply text so one member cannot file the same reply twice;
 * the caller creates the doc with `create()`, which fails if it exists.
 */
function buildAiReplyReportCase(report) {
  const digest = createHash("sha256").update(report.replyText).digest("hex").slice(0, 20);
  return {
    caseId: `ai_${report.reporterUid}_${digest}`,
    doc: {
      userId: report.reporterUid,
      reason: `ai_reply_report:${report.reason}`,
      trigger: report.trigger,
      replyText: report.replyText,
      note: report.note,
      status: "open",
    },
  };
}

module.exports = {
  AI_REPLY_NOTE_MAX,
  AI_REPLY_REASONS,
  AI_REPLY_TEXT_MAX,
  parseAiReplyReport,
  buildAiReplyReportCase,
};
