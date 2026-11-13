/**
 * Local SMTP smoke for registration confirmation mail.
 *
 * Usage:
 *   MAIL_PASS='xxxx xxxx xxxx xxxx' node scripts/smokeRegistrationEmail.js
 *   MAIL_PASS='...' SMOKE_TO=you@example.com node scripts/smokeRegistrationEmail.js
 *
 * Default recipient: team@gudgide.com (reporting inbox).
 * When From===To, check the Gmail Sent folder (Inbox may hide self-mail).
 */
const path = require("path");

// Why: load lib relative to functions/ root regardless of cwd.
const { REPORTING_EMAIL, sendMail, verifySmtp } = require(
  path.join(__dirname, "..", "lib", "mail")
);

async function main() {
  const pass = process.env.MAIL_PASS;
  if (!pass) {
    console.error(
      "MAIL_PASS is required (Google Workspace App Password for team@gudgide.com)."
    );
    console.error(
      "Create one: Google Account → Security → 2-Step Verification → App passwords"
    );
    process.exit(1);
  }

  const to = String(process.env.SMOKE_TO || REPORTING_EMAIL)
    .trim()
    .toLowerCase();
  const code = String(Math.floor(100000 + Math.random() * 900000));

  console.log("Verifying SMTP…", {
    user: process.env.MAIL_USER || "team@injectgroup.com",
    reporting: REPORTING_EMAIL,
    to,
  });
  const smtp = await verifySmtp(pass);
  console.log("SMTP verify OK", smtp);

  const mailMeta = await sendMail({
    mailPass: pass,
    to,
    subject: `gudgide SMTP smoke test · ${code}`,
    text: [
      "gudgide registration email smoke test (local script)",
      "",
      `Probe code: ${code}`,
      `Reporting inbox: ${REPORTING_EMAIL}`,
      `Requested at: ${new Date().toISOString()}`,
    ].join("\n"),
    bccReporting: to !== REPORTING_EMAIL.toLowerCase(),
  });

  console.log("Send OK", {
    messageId: mailMeta.messageId,
    accepted: mailMeta.accepted,
    bccApplied: mailMeta.bccApplied,
    probeCode: code,
    reportingEmail: REPORTING_EMAIL,
  });
  console.log(
    `Check Inbox for ${to}. From is the SMTP user (team@injectgroup.com); reporting target is ${REPORTING_EMAIL}.`
  );
}

main().catch((err) => {
  console.error("Smoke failed:", err?.message || err);
  process.exit(1);
});
