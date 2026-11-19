/**
 * Member reports on chat messages (Apple guideline 1.2 user-generated content).
 *
 * Why: members must be able to report abusive or unsafe messages and see the
 * report reach the team. Rule ids and severities follow
 * docs/design/reporting-and-risk.md. Members may report R1-R8 and R10; R9 and
 * R11 are staff findings, never member reports.
 */

const MEMBER_REPORT_NOTE_MAX = 500;

/**
 * `severe` (R7) hides the message for everyone and raises an urgent alert.
 * Other rules only create a case; the reporter stops seeing the message in-app.
 */
const MEMBER_REPORT_RULES = Object.freeze({
  R1: { trigger: "contact_exfiltration", severe: false },
  R2: { trigger: "safety.scam_finance", severe: false },
  R3: { trigger: "safety.scam_immigration", severe: false },
  R4: { trigger: "health.spam", severe: false },
  R5: { trigger: "health.harassment", severe: false },
  R6: { trigger: "health.pii", severe: false },
  R7: { trigger: "report.severe", severe: true },
  R8: { trigger: "account.impersonation", severe: false },
  R10: { trigger: "advice.unverified", severe: false },
});

/**
 * Validates a member report request. Returns the normalized fields, or an
 * error code the callable maps to `invalid-argument`.
 *
 * @param {{data: unknown, reporterUid: string, allowedRooms: Set<string>}} input
 * @returns {{ok: true, value: object} | {ok: false, error: string}}
 */
function parseMemberReport({ data, reporterUid, allowedRooms }) {
  const payload = data && typeof data === "object" ? data : {};
  const roomId = String(payload.roomId || "").trim();
  const messageId = String(payload.messageId || "").trim();
  const ruleId = String(payload.ruleId || "").trim();
  const note = String(payload.note || "").trim().slice(0, MEMBER_REPORT_NOTE_MAX);

  if (!allowedRooms.has(roomId)) return { ok: false, error: "room_not_allowed" };
  if (!messageId || messageId.includes("/")) return { ok: false, error: "message_id_required" };
  if (!Object.prototype.hasOwnProperty.call(MEMBER_REPORT_RULES, ruleId)) {
    return { ok: false, error: "rule_not_reportable" };
  }
  if (!reporterUid) return { ok: false, error: "sign_in_required" };

  const rule = MEMBER_REPORT_RULES[ruleId];
  return {
    ok: true,
    value: {
      roomId,
      messageId,
      ruleId,
      trigger: rule.trigger,
      severe: rule.severe,
      note,
      reporterUid,
    },
  };
}

/**
 * Decides whether a message can be reported. Own messages, the AI guide,
 * system notices, and messages already hidden are not reportable.
 *
 * @param {{target: object | undefined, reporterUid: string}} input
 * @returns {{ok: true} | {ok: false, error: string}}
 */
function checkReportable({ target, reporterUid }) {
  if (!target) return { ok: false, error: "message_not_found" };
  if (target.authorId === reporterUid) return { ok: false, error: "own_message" };
  if (target.fromAi === true || target.isSystem === true) {
    return { ok: false, error: "not_a_member_message" };
  }
  if (target.status !== "active") return { ok: false, error: "already_hidden" };
  return { ok: true };
}

/**
 * Case document for the staff queue (`escalations`). The id is deterministic so
 * one member cannot file the same report twice; the caller creates it with
 * `create()`, which fails if it already exists.
 */
function buildMemberReportCase(report, targetAuthorId) {
  const caseId = `member_${report.roomId}_${report.messageId}_${report.reporterUid}`;
  return {
    caseId,
    doc: {
      userId: report.reporterUid,
      reason: `member_report:${report.ruleId}`,
      ruleId: report.ruleId,
      trigger: report.trigger,
      roomId: report.roomId,
      messageId: report.messageId,
      targetAuthorId: targetAuthorId || "",
      note: report.note,
      status: "open",
      hidForEveryone: report.severe,
    },
  };
}

module.exports = {
  MEMBER_REPORT_NOTE_MAX,
  MEMBER_REPORT_RULES,
  parseMemberReport,
  checkReportable,
  buildMemberReportCase,
};
