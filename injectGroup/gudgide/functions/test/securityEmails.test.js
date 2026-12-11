const test = require("node:test");
const assert = require("node:assert/strict");
const {
  buildPasswordResetEmail,
  buildEmailChangeEmail,
  buildAccountDeletionCoolingOffEmail,
  buildAccountDeletionOpsReportEmail,
  buildPlanExpiryReminderEmail,
  buildSignupWelcomeEmail,
} = require("../lib/brandedEmail");
const {
  buildRegistrationConfirmationEmail,
  buildLoginConfirmationEmail,
} = require("../lib/registrationEmailHtml");
const {
  RESET_LIMITS,
  decideWindow,
  isRecentLogin,
  normalizeEmail,
  sendBrandedEmailChange,
  sendBrandedPasswordReset,
} = require("../lib/accountSecurityMail");

const WARRIORS = "gudgide-email-warriors-hero.jpg";
const BOTS = "gudgide-email-bots-hero.jpg";
const PANIC = "gudgide-email-panic-office-hero.gif";
const RENEW = "gudgide-email-renew-journey-hero.gif";
const NOW = Date.parse("2026-11-19T10:00:00Z");

function heroFiles(mail) {
  return mail.attachments.map((a) => a.filename);
}

/** Minimal Firestore stand-in: collections of docs plus transactions. */
function fakeDb() {
  const docs = new Map();
  return {
    docs,
    collection: (name) => ({
      doc: (id) => ({ path: `${name}/${id}` }),
    }),
    runTransaction: async (fn) =>
      fn({
        get: async (ref) => ({
          exists: docs.has(ref.path),
          data: () => docs.get(ref.path),
        }),
        set: (ref, value) => docs.set(ref.path, value),
      }),
  };
}

function resetDeps(overrides = {}) {
  const sent = [];
  return {
    sent,
    deps: {
      db: fakeDb(),
      auth: {
        generatePasswordResetLink: async (email) =>
          `https://gudgide.firebaseapp.com/__/auth/action?mode=resetPassword&oobCode=abc&e=${email}`,
      },
      deliver: async (mail) => sent.push(mail),
      email: "ada@example.com",
      ip: "203.0.113.7",
      nowMs: NOW,
      ...overrides,
    },
  };
}

test("security emails use the warrior hero, other emails keep the bots hero", () => {
  const security = [
    buildPasswordResetEmail({ email: "a@b.co", resetUrl: "https://x.test/r" }),
    buildEmailChangeEmail({
      currentEmail: "a@b.co",
      newEmail: "c@d.co",
      verifyUrl: "https://x.test/v",
    }),
    buildRegistrationConfirmationEmail({ code: "123456", email: "a@b.co" }),
    buildLoginConfirmationEmail({ code: "654321", email: "a@b.co" }),
  ];
  for (const mail of security) {
    assert.ok(heroFiles(mail).includes(WARRIORS), mail.subject);
    assert.ok(!heroFiles(mail).includes(BOTS), mail.subject);
    assert.match(mail.html, /gudgide-warriors-hero@cid/);
  }
  const loginMail = buildLoginConfirmationEmail({
    code: "654321",
    email: "ada@example.com",
    firstName: "Ada",
  });
  assert.match(loginMail.subject, /654321/);
  assert.match(loginMail.text, /Sign-in confirmation|Hi Ada/i);
  assert.match(loginMail.html, /654321|654 321/);
  const welcome = buildSignupWelcomeEmail({ firstName: "Ada" });
  assert.ok(heroFiles(welcome).includes(BOTS));
  assert.ok(!heroFiles(welcome).includes(WARRIORS));
});

test("deletion emails use the panic-office GIF hero with a matching CID attachment", () => {
  const mails = [
    buildAccountDeletionCoolingOffEmail({ email: "a@b.co" }),
    buildAccountDeletionOpsReportEmail({ email: "a@b.co" }),
  ];
  for (const mail of mails) {
    const hero = mail.attachments.find((a) => a.filename === PANIC);
    assert.ok(hero, mail.subject);
    assert.equal(hero.contentType, "image/gif");
    assert.match(mail.html, /gudgide-panic-office-hero@cid/);
    assert.ok(!heroFiles(mail).includes(WARRIORS), mail.subject);
    assert.ok(!heroFiles(mail).includes(BOTS), mail.subject);
  }
});

test("plan-expiry reminder uses renew GIF and finish-what-you-started copy", () => {
  const mail = buildPlanExpiryReminderEmail({
    email: "Ada@Example.com",
    expiresLabel: "on 11 December 2026 (UTC)",
  });
  const hero = mail.attachments.find((a) => a.filename === RENEW);
  assert.ok(hero, mail.subject);
  assert.equal(hero.contentType, "image/gif");
  assert.match(mail.html, /gudgide-renew-journey-hero@cid/);
  assert.ok(!heroFiles(mail).includes(PANIC));
  assert.ok(!heroFiles(mail).includes(BOTS));
  assert.match(mail.subject, /finish what you started/i);
  assert.match(mail.html, /honest split/i);
  assert.match(mail.html, /Stays with you, always/i);
  assert.match(mail.html, /Pauses without Plus/i);
  assert.match(mail.html, /pick up whenever you.?re ready/i);
  assert.match(mail.html, /Renew Plus/);
  assert.match(mail.text, /Your past is yours|finish what you started/i);
  assert.doesNotMatch(mail.html, /Renew to keep Stages 2/);
  assert.doesNotMatch(mail.subject, /Plus ends soon/i);
  assert.doesNotMatch(mail.html, /Community Lounge peer chat stays on Free/);
});

test("deletion mail to the member promises a call, and masks the number", () => {
  const mail = buildAccountDeletionCoolingOffEmail({
    email: "Ada@Example.com",
    dueLabel: "on 20 December 2026 (UTC)",
    requestId: "ABC123",
    contactPreference: "phone",
    phone: "+447700900123",
  });
  assert.match(mail.text, /will call you on the number ending 123/);
  assert.match(mail.html, /will call you on the number ending 123/);
  assert.ok(!mail.text.includes("7700900123"));
  assert.ok(!mail.html.includes("7700900123"));
});

test("deletion mail to the member switches to email when they prefer email", () => {
  const mail = buildAccountDeletionCoolingOffEmail({
    email: "ada@example.com",
    contactPreference: "email",
  });
  assert.match(mail.text, /will email you at ada@example\.com rather than call/);
  assert.ok(!/will call you/.test(mail.text));
});

test("deletion ops report is a priority mail with reason, contact and request id", () => {
  const mail = buildAccountDeletionOpsReportEmail({
    requestId: "ABC123",
    uid: "uid-1",
    fullLegalName: "Ada Lovelace",
    email: "ada@example.com",
    phone: "+447700900123",
    contactPreference: "phone",
    reasonLabel: "It costs too much",
    reasonDetail: "Plus is out of my budget <b>now</b>",
    dueLabel: "on 20 December 2026 (UTC)",
  });
  assert.match(
    mail.subject,
    /^\[PRIORITY · NORMAL\] Account deletion · ada@example\.com$/
  );
  assert.match(mail.text, /CALL \+447700900123/);
  assert.match(mail.text, /request: ABC123/);
  assert.match(mail.text, /reason: It costs too much/);
  assert.match(mail.text, /priority: normal \(orange\)/);
  assert.ok(mail.html.includes("Plus is out of my budget &lt;b&gt;now&lt;/b&gt;"));
  assert.match(mail.html, /Call this member/);
});

test("complaint deletion ops report uses the complaint priority tag", () => {
  const mail = buildAccountDeletionOpsReportEmail({
    requestId: "ABC123",
    email: "ada@example.com",
    contactPreference: "email",
    reasonLabel: "I had a poor support experience",
    hasComplaint: true,
  });
  assert.match(
    mail.subject,
    /^\[PRIORITY · COMPLAINT\] Account deletion · ada@example\.com$/
  );
  assert.match(mail.text, /priority: complaint \(red\)/);
});

test("deletion ops report tells the team to email when the member prefers email", () => {
  const mail = buildAccountDeletionOpsReportEmail({
    requestId: "ABC123",
    email: "ada@example.com",
    contactPreference: "email",
    reasonLabel: "Not given",
  });
  assert.match(mail.text, /EMAIL ada@example\.com — member prefers email/);
  assert.match(mail.html, /Email this member/);
});

test("every CID referenced in a security email has a matching attachment", () => {
  const mail = buildPasswordResetEmail({
    email: "a@b.co",
    resetUrl: "https://x.test/r",
  });
  const cids = [...mail.html.matchAll(/cid:([^"]+)"/g)].map((m) => m[1]);
  const attached = mail.attachments.map((a) => a.cid);
  for (const cid of cids) assert.ok(attached.includes(cid), cid);
});

test("password reset email carries the link in html and text and escapes it", () => {
  const url = "https://x.test/a?mode=resetPassword&oobCode=1\"<b>";
  const mail = buildPasswordResetEmail({ email: "Ada@Example.com", resetUrl: url });
  assert.ok(mail.text.includes(url));
  assert.ok(mail.text.includes("ada@example.com"));
  assert.ok(mail.html.includes("&amp;oobCode=1&quot;&lt;b&gt;"));
  assert.ok(!mail.html.includes('"<b>'));
  assert.match(mail.html, /Choose a new password/);
});

test("normalizeEmail lowercases and rejects malformed addresses", () => {
  assert.equal(normalizeEmail(" Ada@Example.COM "), "ada@example.com");
  assert.equal(normalizeEmail("not-an-email"), null);
  assert.equal(normalizeEmail(""), null);
  assert.equal(normalizeEmail(undefined), null);
  assert.equal(normalizeEmail(`${"a".repeat(250)}@x.co`), null);
});

test("decideWindow counts inside the window, blocks at the limit, then resets", () => {
  const base = { limit: 3, windowMs: 1000 };
  const first = decideWindow({ ...base, count: 0, windowStartMs: NaN, nowMs: 0 });
  assert.deepEqual(first, { allowed: true, count: 1, windowStartMs: 0 });
  const third = decideWindow({ ...base, count: 2, windowStartMs: 0, nowMs: 500 });
  assert.equal(third.allowed, true);
  assert.equal(third.count, 3);
  const blocked = decideWindow({ ...base, count: 3, windowStartMs: 0, nowMs: 999 });
  assert.equal(blocked.allowed, false);
  const reset = decideWindow({ ...base, count: 3, windowStartMs: 0, nowMs: 1000 });
  assert.deepEqual(reset, { allowed: true, count: 1, windowStartMs: 1000 });
});

test("isRecentLogin accepts fresh auth_time and rejects stale or missing", () => {
  const nowSec = NOW / 1000;
  assert.equal(isRecentLogin(nowSec - 60, NOW), true);
  assert.equal(isRecentLogin(nowSec - 60 * 60, NOW), false);
  assert.equal(isRecentLogin(undefined, NOW), false);
});

test("reset for a known account sends one branded mail to that address only", async () => {
  const { sent, deps } = resetDeps();
  assert.equal(await sendBrandedPasswordReset(deps), "sent");
  assert.equal(sent.length, 1);
  assert.equal(sent[0].to, "ada@example.com");
  assert.match(sent[0].html, /gudgide-warriors-hero@cid/);
});

test("reset for an unknown account sends nothing and does not throw", async () => {
  const { sent, deps } = resetDeps({
    auth: {
      generatePasswordResetLink: async () => {
        const err = new Error("no user");
        err.code = "auth/user-not-found";
        throw err;
      },
    },
  });
  assert.equal(await sendBrandedPasswordReset(deps), "unknown_account");
  assert.equal(sent.length, 0);
});

test("reset surfaces SMTP failure as an outcome, not an exception", async () => {
  const { deps } = resetDeps({
    deliver: async () => {
      throw new Error("smtp_down");
    },
  });
  assert.equal(await sendBrandedPasswordReset(deps), "delivery_failed");
});

test("reset is throttled per email, silently, after the hourly cap", async () => {
  const { sent, deps } = resetDeps();
  for (let i = 0; i < RESET_LIMITS.emailPerHour; i += 1) {
    assert.equal(await sendBrandedPasswordReset(deps), "sent");
  }
  assert.equal(await sendBrandedPasswordReset(deps), "email_throttled");
  assert.equal(sent.length, RESET_LIMITS.emailPerHour);
});

test("reset is throttled per IP across different addresses", async () => {
  const { deps } = resetDeps();
  for (let i = 0; i < RESET_LIMITS.ipPerHour; i += 1) {
    const outcome = await sendBrandedPasswordReset({
      ...deps,
      email: `user${i}@example.com`,
    });
    assert.equal(outcome, "sent");
  }
  const outcome = await sendBrandedPasswordReset({
    ...deps,
    email: "another@example.com",
  });
  assert.equal(outcome, "ip_throttled");
});

function changeDeps(overrides = {}) {
  const sent = [];
  return {
    sent,
    deps: {
      auth: {
        getUserByEmail: async () => {
          const err = new Error("no user");
          err.code = "auth/user-not-found";
          throw err;
        },
        generateVerifyAndChangeEmailLink: async (_cur, next) =>
          `https://gudgide.firebaseapp.com/__/auth/action?mode=verifyAndChangeEmail&e=${next}`,
      },
      deliver: async (mail) => sent.push(mail),
      currentEmail: "ada@example.com",
      newEmail: "ada@new.example.com",
      ...overrides,
    },
  };
}

test("email change mails the verify link to the new address", async () => {
  const { sent, deps } = changeDeps();
  await sendBrandedEmailChange(deps);
  assert.equal(sent.length, 1);
  assert.equal(sent[0].to, "ada@new.example.com");
  assert.match(sent[0].text, /ada@example\.com to ada@new\.example\.com/);
});

test("email change refuses an address that already has an account", async () => {
  const { sent, deps } = changeDeps({
    auth: {
      getUserByEmail: async () => ({ uid: "someone" }),
      generateVerifyAndChangeEmailLink: async () => "unused",
    },
  });
  await assert.rejects(() => sendBrandedEmailChange(deps), {
    code: "email_in_use",
  });
  assert.equal(sent.length, 0);
});

test("email change refuses the unchanged address", async () => {
  const { deps } = changeDeps({ newEmail: "ada@example.com" });
  await assert.rejects(() => sendBrandedEmailChange(deps), {
    code: "email_unchanged",
  });
});
