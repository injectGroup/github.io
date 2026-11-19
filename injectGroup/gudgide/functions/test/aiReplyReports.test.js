const test = require("node:test");
const assert = require("node:assert/strict");
const {
  AI_REPLY_NOTE_MAX,
  parseAiReplyReport,
  buildAiReplyReportCase,
} = require("../lib/aiReplyReports");

const base = { reason: "offensive", replyText: "  a reply  ", note: "  rude  " };

test("accepts a valid AI reply report and maps the reason to a trigger", () => {
  const parsed = parseAiReplyReport({ data: base, reporterUid: "u1" });
  assert.equal(parsed.ok, true);
  assert.equal(parsed.value.trigger, "health.harassment");
  assert.equal(parsed.value.replyText, "a reply");
  assert.equal(parsed.value.note, "rude");
});

test("rejects unknown reasons, empty replies, and signed-out callers", () => {
  assert.equal(
    parseAiReplyReport({ data: { ...base, reason: "nope" }, reporterUid: "u1" }).error,
    "reason_not_reportable",
  );
  assert.equal(
    parseAiReplyReport({ data: { ...base, replyText: "  " }, reporterUid: "u1" }).error,
    "reply_text_required",
  );
  assert.equal(parseAiReplyReport({ data: base, reporterUid: "" }).error, "sign_in_required");
});

test("truncates a long note", () => {
  const parsed = parseAiReplyReport({
    data: { ...base, note: "x".repeat(AI_REPLY_NOTE_MAX + 50) },
    reporterUid: "u1",
  });
  assert.equal(parsed.value.note.length, AI_REPLY_NOTE_MAX);
});

test("the case id is stable per reporter and reply", () => {
  const a = parseAiReplyReport({ data: base, reporterUid: "u1" }).value;
  const b = parseAiReplyReport({ data: base, reporterUid: "u1" }).value;
  const other = parseAiReplyReport({ data: { ...base, replyText: "different" }, reporterUid: "u1" }).value;
  assert.equal(buildAiReplyReportCase(a).caseId, buildAiReplyReportCase(b).caseId);
  assert.notEqual(buildAiReplyReportCase(a).caseId, buildAiReplyReportCase(other).caseId);
  assert.equal(buildAiReplyReportCase(a).doc.reason, "ai_reply_report:offensive");
});
