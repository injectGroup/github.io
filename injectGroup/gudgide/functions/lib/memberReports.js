/**
 * Member reports on chat messages (Apple guideline 1.2 user-generated content).
 *
 * Why: members must be able to report abusive or unsafe messages and see the
 * report reach the team. Rule ids and severities follow
 * docs/design/reporting-and-risk.md. Members may report R1-R8 and R10; R9 and
 * R11 are staff findings, never member reports.
 */

const MEMBER_REPORT_NOTE_MAX = 500;
const MEMBER_REPORT_MESSAGE_MAX = 1000;

/**
 * `severe` (R7) hides the message for everyone and raises an urgent alert.
 * Other rules only create a case; the reporter stops seeing the message in-app.
 * `label` is the plain-English reason shown to staff; it matches the app's
 * report sheet (lib/core/member_report_rules.dart).
 */
const MEMBER_REPORT_RULES = Object.freeze({
  R1: { trigger: "contact_exfiltration", severe: false, label: "Asking me to talk off gudgide" },
  R2: { trigger: "safety.scam_finance", severe: false, label: "A scam or a request for upfront payment" },
  R3: { trigger: "safety.scam_immigration", severe: false, label: "Fake documents or selling visas" },
  R4: { trigger: "health.spam", severe: false, label: "Spam or unauthorised promotion" },
  R5: { trigger: "health.harassment", severe: false, label: "Harassment or disrespect" },
  R6: { trigger: "health.pii", severe: false, label: "Sharing someone else's personal details" },
  R7: {
    trigger: "report.severe",
    severe: true,
    label: "Threats, harm to children, sexual exploitation or doxxing",
  },
  R8: { trigger: "account.impersonation", severe: false, label: "Pretending to be someone else" },
  R10: {
    trigger: "advice.unverified",
    severe: false,
    label: "Personal immigration or legal advice stated as fact",
  },
});

/**
 * Human room name for staff mail, e.g. `uk_launchpad` -> `UK · Launchpad`.
 * Why: staff should not have to decode room ids.
 *
 * @param {string} roomId
 * @returns {string}
 */
function memberReportRoomLabel(roomId) {
  const id = String(roomId || "");
  if (id === "uk_general") return "UK · Community Lounge";
  if (id === "ng_general") return "NG · Community Lounge";
  const [corridor = "", ...topicParts] = id.split("_");
  if (!corridor) return "Unknown room";
  const topic = topicParts
    .filter(Boolean)
    .map((part) => part.charAt(0).toUpperCase() + part.slice(1))
    .join(" ");
  const corridorLabel = corridor.toUpperCase();
  return topic ? `${corridorLabel} · ${topic}` : corridorLabel;
}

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
 *
 * `kind` marks the case for the member-report queue and for the AI review
 * trigger. `messageText` is a snapshot so staff can read the report even if
 * the message is later deleted.
 */
function buildMemberReportCase(report, targetAuthorId, messageText = "") {
  const caseId = `member_${report.roomId}_${report.messageId}_${report.reporterUid}`;
  return {
    caseId,
    doc: {
      kind: "member_report",
      userId: report.reporterUid,
      reason: `member_report:${report.ruleId}`,
      ruleId: report.ruleId,
      ruleLabel: MEMBER_REPORT_RULES[report.ruleId]?.label || report.ruleId,
      trigger: report.trigger,
      roomId: report.roomId,
      messageId: report.messageId,
      messageText: String(messageText || "").slice(0, MEMBER_REPORT_MESSAGE_MAX),
      targetAuthorId: targetAuthorId || "",
      note: report.note,
      status: "open",
      hidForEveryone: report.severe,
    },
  };
}

module.exports = {
  MEMBER_REPORT_NOTE_MAX,
  MEMBER_REPORT_MESSAGE_MAX,
  MEMBER_REPORT_RULES,
  memberReportRoomLabel,
  parseMemberReport,
  checkReportable,
  buildMemberReportCase,
};
