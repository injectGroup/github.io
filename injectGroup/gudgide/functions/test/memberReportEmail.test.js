const test = require("node:test");
const assert = require("node:assert/strict");
const { buildMemberReportEmail } = require("../lib/brandedEmail");

const reporter = {
  uid: "UsAdtY2RmaYS4hXxC4Js90FRJMJ2",
  fullName: "Ada Okafor",
  chatName: "Ada Okafor",
  email: "ada@example.com",
};
const reported = {
  uid: "SamUid00000000000000000001",
  fullName: "",
  chatName: "Spammer Sam",
  email: "sam@example.com",
};
const base = {
  severe: false,
  ruleLabel: "Spam or unauthorised promotion",
  roomLabel: "UK · Launchpad",
  reporter,
  reported,
  messageText: "thank you.",
  note: "",
  ticketId: "member_uk_launchpad_msg1_UsAdtY2RmaYS4hXxC4Js90FRJMJ2",
  reportedAt: new Date("2026-11-20T21:24:31.096Z"),
};

test("subject and text name the reason and both members in plain English", () => {
  const mail = buildMemberReportEmail(base);

  assert.equal(
    mail.subject,
    "Member report: Spam or unauthorised promotion · message by Spammer Sam"
  );
  assert.match(
    mail.text,
    /Ada Okafor reported a message from Spammer Sam in UK · Launchpad\./
  );
  assert.match(mail.text, /Reason: Spam or unauthorised promotion/);
  assert.match(mail.text, /Reported at: 20 November 2026, 21:24 UTC/);
  assert.match(mail.text, /Email: ada@example\.com/);
  assert.match(mail.text, /Email: sam@example\.com/);
  assert.match(mail.text, /Full name: Not on file/);
  assert.match(mail.text, /"thank you\."/);
  assert.match(mail.text, /Reporter's note: No note added\./);
  assert.match(mail.text, /Reference: member_uk_launchpad_msg1_/);
});

test("the email has no raw alert keys or rule codes", () => {
  const mail = buildMemberReportEmail(base);

  assert.doesNotMatch(mail.text, /^kind:/m);
  assert.doesNotMatch(mail.text, /^escalationId:/m);
  assert.doesNotMatch(mail.text, /\bR4\b/);
});

test("severe reports are marked urgent and say the message is hidden", () => {
  const mail = buildMemberReportEmail({
    ...base,
    severe: true,
    ruleLabel: "Threats, harm to children, sexual exploitation or doxxing",
  });

  assert.match(mail.subject, /^Urgent member report: /);
  assert.match(mail.text, /Message hidden for everyone: Yes/);
  assert.match(mail.html, /hidden for everyone/);
});

test("non-severe reports say the message is not hidden", () => {
  const mail = buildMemberReportEmail(base);

  assert.match(mail.subject, /^Member report: /);
  assert.match(mail.text, /Message hidden for everyone: No/);
});

test("the reporter's note is shown trimmed", () => {
  const mail = buildMemberReportEmail({ ...base, note: "  Please remove this  " });

  assert.match(mail.text, /Reporter's note: Please remove this$/m);
});

test("member text is escaped in the HTML body", () => {
  const mail = buildMemberReportEmail({
    ...base,
    messageText: "<img src=x onerror=alert(1)>",
    note: "<b>bold</b>",
  });

  assert.doesNotMatch(mail.html, /<img src=x/);
  assert.match(mail.html, /&lt;img src=x onerror=alert\(1\)&gt;/);
  assert.doesNotMatch(mail.html, /<b>bold<\/b>/);
});

test("blank messages and notes still read clearly", () => {
  const mail = buildMemberReportEmail({ ...base, messageText: "   ", note: "" });

  assert.match(mail.text, /"\(no text\)"/);
  assert.match(mail.text, /Reporter's note: No note added\./);
});
