const test = require("node:test");
const assert = require("node:assert/strict");
const {
  MEMBER_REPORT_NOTE_MAX,
  MEMBER_REPORT_RULES,
  memberReportRoomLabel,
  parseMemberReport,
  checkReportable,
  buildMemberReportCase,
} = require("../lib/memberReports");

const rooms = new Set(["uk_launchpad", "ng_arrival"]);
const base = {
  roomId: "uk_launchpad",
  messageId: "msg123",
  ruleId: "R5",
  note: "  insulting  ",
};

test("accepts a valid member report and maps the rule trigger", () => {
  const parsed = parseMemberReport({ data: base, reporterUid: "u1", allowedRooms: rooms });
  assert.equal(parsed.ok, true);
  assert.equal(parsed.value.trigger, "health.harassment");
  assert.equal(parsed.value.severe, false);
  assert.equal(parsed.value.note, "insulting");
});

test("R7 is the only severe rule", () => {
  const parsed = parseMemberReport({
    data: { ...base, ruleId: "R7" },
    reporterUid: "u1",
    allowedRooms: rooms,
  });
  assert.equal(parsed.ok, true);
  assert.equal(parsed.value.severe, true);
});

test("staff-only rules cannot be reported by members", () => {
  for (const ruleId of ["R9", "R11", "R99", ""]) {
    const parsed = parseMemberReport({
      data: { ...base, ruleId },
      reporterUid: "u1",
      allowedRooms: rooms,
    });
    assert.equal(parsed.ok, false, ruleId);
    assert.equal(parsed.error, "rule_not_reportable");
  }
});

test("rejects unknown rooms and message ids that look like paths", () => {
  assert.equal(
    parseMemberReport({ data: { ...base, roomId: "uk_general" }, reporterUid: "u1", allowedRooms: rooms }).error,
    "room_not_allowed",
  );
  assert.equal(
    parseMemberReport({ data: { ...base, messageId: "a/b" }, reporterUid: "u1", allowedRooms: rooms }).error,
    "message_id_required",
  );
});

test("caps the note length", () => {
  const parsed = parseMemberReport({
    data: { ...base, note: "x".repeat(MEMBER_REPORT_NOTE_MAX + 50) },
    reporterUid: "u1",
    allowedRooms: rooms,
  });
  assert.equal(parsed.value.note.length, MEMBER_REPORT_NOTE_MAX);
});

test("own messages, AI and system notices are not reportable", () => {
  assert.equal(checkReportable({ target: { authorId: "u1", status: "active" }, reporterUid: "u1" }).error, "own_message");
  assert.equal(
    checkReportable({ target: { authorId: "gudgide_ai", fromAi: true, status: "active" }, reporterUid: "u1" }).error,
    "not_a_member_message",
  );
  assert.equal(
    checkReportable({ target: { authorId: "sys", isSystem: true, status: "active" }, reporterUid: "u1" }).error,
    "not_a_member_message",
  );
});

test("missing or already hidden messages are not reportable", () => {
  assert.equal(checkReportable({ target: undefined, reporterUid: "u1" }).error, "message_not_found");
  assert.equal(
    checkReportable({ target: { authorId: "u2", status: "hidden" }, reporterUid: "u1" }).error,
    "already_hidden",
  );
  assert.equal(checkReportable({ target: { authorId: "u2", status: "active" }, reporterUid: "u1" }).ok, true);
});

test("the case id is deterministic per reporter and message", () => {
  const parsed = parseMemberReport({ data: base, reporterUid: "u1", allowedRooms: rooms }).value;
  const first = buildMemberReportCase(parsed, "u2");
  const second = buildMemberReportCase(parsed, "u2");
  assert.equal(first.caseId, "member_uk_launchpad_msg123_u1");
  assert.equal(first.caseId, second.caseId);
});

test("every member rule has a plain-English label for the staff email", () => {
  for (const [ruleId, rule] of Object.entries(MEMBER_REPORT_RULES)) {
    assert.ok(rule.label && rule.label.length > 10, ruleId);
    assert.doesNotMatch(rule.label, /^R\d+$/, ruleId);
  }
  assert.equal(MEMBER_REPORT_RULES.R4.label, "Spam or unauthorised promotion");
});

test("room ids read as room names for staff", () => {
  assert.equal(memberReportRoomLabel("uk_launchpad"), "UK · Launchpad");
  assert.equal(memberReportRoomLabel("ng_arrival"), "NG · Arrival");
  assert.equal(memberReportRoomLabel("uk_general"), "UK · Community Lounge");
  assert.equal(memberReportRoomLabel(""), "Unknown room");
});

test("the case records who reported what, and whether it hid the message", () => {
  const severe = parseMemberReport({
    data: { ...base, ruleId: "R7" },
    reporterUid: "u1",
    allowedRooms: rooms,
  }).value;
  const { doc } = buildMemberReportCase(severe, "u2");
  assert.equal(doc.reason, "member_report:R7");
  assert.equal(doc.targetAuthorId, "u2");
  assert.equal(doc.hidForEveryone, true);
  assert.equal(doc.status, "open");
});
