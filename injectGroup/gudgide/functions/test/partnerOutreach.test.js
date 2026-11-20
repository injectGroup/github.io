const test = require("node:test");
const assert = require("node:assert/strict");
const { PartnerError } = require("../lib/partnerCrm");
const { sendPartnerRequest, OUTREACH_INTERVAL_MS } = require("../lib/partnerOutreach");
const { buildPartnershipRequestEmail } = require("../lib/brandedEmail");
const { createFakeDb } = require("./support/fakeFirestore");

const actor = { uid: "staff1" };
const now = new Date("2026-11-20T12:00:00Z");

const rejects = (promise, code) =>
  assert.rejects(promise, (e) => e instanceof PartnerError && e.code === code);

const partner = (extra = {}) => ({
  name: "Gateway Immigration",
  relationship: "partner",
  status: "prospect",
  contacts: [
    { name: "Ada", email: "ada@gateway.example" },
    { name: "Bola", email: "Bola@Gateway.example" },
  ],
  ...extra,
});

function senderSpy(fail = false) {
  const sent = [];
  return {
    sent,
    send: async (mail) => {
      if (fail) throw new Error("smtp down");
      sent.push(mail);
      return { messageId: "m1" };
    },
  };
}

test("preview shows the recipient and wording without sending or writing", async () => {
  const db = createFakeDb({ "partners/p": partner() });
  const spy = senderSpy();
  const out = await sendPartnerRequest(db, actor, { partnerId: "p", preview: true }, { send: spy.send, now });
  assert.equal(out.preview.to, "ada@gateway.example");
  assert.match(out.preview.subject, /Gateway Immigration/);
  assert.match(out.preview.text, /Hello Ada,/);
  assert.equal(spy.sent.length, 0);
  assert.equal(db.read("partners/p").lastOutreachAt, undefined);
});

test("sending mails a saved contact, advances a prospect and logs the mail", async () => {
  const db = createFakeDb({ "partners/p": partner() });
  const spy = senderSpy();
  const out = await sendPartnerRequest(
    db,
    actor,
    { partnerId: "p", contactEmail: "bola@gateway.example", message: "Let us talk about referrals." },
    { send: spy.send, now }
  );
  assert.equal(out.sentTo, "Bola@Gateway.example");
  assert.equal(spy.sent[0].to, "Bola@Gateway.example");
  assert.match(spy.sent[0].text, /Let us talk about referrals\./);
  const doc = db.read("partners/p");
  assert.equal(doc.status, "contacted");
  assert.equal(doc.lastOutreachAt.getTime(), now.getTime());
  const row = db.activity("p")[0];
  assert.deepEqual([row.type, row.by], ["outreach", "staff1"]);
});

test("the recipient must be a saved contact, never free text", async () => {
  const db = createFakeDb({ "partners/p": partner() });
  await rejects(
    sendPartnerRequest(db, actor, { partnerId: "p", contactEmail: "evil@x.example" }, { send: senderSpy().send, now }),
    "invalid-argument"
  );
  const noContact = createFakeDb({ "partners/p": partner({ contacts: [{ name: "Ada" }] }) });
  await rejects(
    sendPartnerRequest(noContact, actor, { partnerId: "p" }, { send: senderSpy().send, now }),
    "failed-precondition"
  );
});

test("a second request inside seven days is refused; after seven days it is allowed", async () => {
  const db = createFakeDb({ "partners/p": partner() });
  const spy = senderSpy();
  await sendPartnerRequest(db, actor, { partnerId: "p" }, { send: spy.send, now });
  await rejects(
    sendPartnerRequest(db, actor, { partnerId: "p" }, { send: spy.send, now: new Date(now.getTime() + 60_000) }),
    "resource-exhausted"
  );
  assert.equal(spy.sent.length, 1);
  await sendPartnerRequest(
    db,
    actor,
    { partnerId: "p" },
    { send: spy.send, now: new Date(now.getTime() + OUTREACH_INTERVAL_MS + 1) }
  );
  assert.equal(spy.sent.length, 2);
});

test("a failed send records nothing and frees the weekly slot", async () => {
  const db = createFakeDb({ "partners/p": partner() });
  await rejects(
    sendPartnerRequest(db, actor, { partnerId: "p" }, { send: senderSpy(true).send, now }),
    "unavailable"
  );
  const doc = db.read("partners/p");
  assert.equal(doc.lastOutreachAt, null);
  assert.equal(doc.status, "prospect");
  assert.equal(db.activity("p").length, 0);
  const spy = senderSpy();
  await sendPartnerRequest(db, actor, { partnerId: "p" }, { send: spy.send, now });
  assert.equal(spy.sent.length, 1);
});

test("only early-stage partners and listed resources can be mailed", async () => {
  for (const extra of [
    { status: "active" },
    { status: "declined" },
    { relationship: "competitor" },
    { relationship: "context" },
  ]) {
    const db = createFakeDb({ "partners/p": partner(extra) });
    await rejects(
      sendPartnerRequest(db, actor, { partnerId: "p" }, { send: senderSpy().send, now }),
      "failed-precondition"
    );
  }
  await rejects(
    sendPartnerRequest(createFakeDb(), actor, { partnerId: "nope" }, { send: senderSpy().send, now }),
    "not-found"
  );
});

test("an over-long message is refused", async () => {
  const db = createFakeDb({ "partners/p": partner() });
  await rejects(
    sendPartnerRequest(db, actor, { partnerId: "p", message: "x".repeat(1501) }, { send: senderSpy().send, now }),
    "invalid-argument"
  );
});

test("the email escapes staff-written text in the HTML body", () => {
  const mail = buildPartnershipRequestEmail({
    partnerName: "Acme <b>",
    contactName: "Ada",
    message: "Hello <script>alert(1)</script>\n\nSecond paragraph",
  });
  assert.equal(mail.html.includes("<script>"), false);
  assert.ok(mail.html.includes("&lt;script&gt;"));
  assert.match(mail.text, /Second paragraph/);
});
