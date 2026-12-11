/**
 * Smoke-send all branded HTML templates to the reporting inbox.
 *
 * Usage:
 *   MAIL_PASS='xxxx' node scripts/smokeAllBrandedEmails.js
 *   MAIL_PASS='...' SMOKE_TO=you@example.com node scripts/smokeAllBrandedEmails.js
 */
const path = require("path");

const { REPORTING_EMAIL, sendMail, verifySmtp } = require(
  path.join(__dirname, "..", "lib", "mail")
);
const { buildRegistrationConfirmationEmail } = require(
  path.join(__dirname, "..", "lib", "registrationEmailHtml")
);
const {
  buildSignupWelcomeEmail,
  buildOtpOpsReportEmail,
  buildSignupOpsReportEmail,
  buildPaymentOpsReportEmail,
  buildPaymentEmail,
  buildAlertEmail,
  buildFeedbackOpsReportEmail,
  buildPasswordResetEmail,
  buildEmailChangeEmail,
  buildAccountDeletionCoolingOffEmail,
  buildAccountDeletionOpsReportEmail,
  buildPlanExpiryReminderEmail,
} = require(path.join(__dirname, "..", "lib", "brandedEmail"));

async function main() {
  const pass = process.env.MAIL_PASS;
  if (!pass) {
    console.error("MAIL_PASS is required");
    process.exit(1);
  }

  const to = String(process.env.SMOKE_TO || REPORTING_EMAIL)
    .trim()
    .toLowerCase();

  console.log("Verifying SMTP…", { to, reporting: REPORTING_EMAIL });
  const smtp = await verifySmtp(pass);
  console.log("SMTP OK", smtp);

  const code = String(Math.floor(100000 + Math.random() * 900000));
  const messages = [
    {
      key: "otp-customer",
      ...buildRegistrationConfirmationEmail({
        code,
        email: "customer@example.com",
        firstName: "Ada",
        pathway: "students",
        expiresMinutes: 15,
      }),
      subjectPrefix: "[preview · otp-customer] ",
    },
    {
      key: "password-reset",
      ...buildPasswordResetEmail({
        email: "customer@example.com",
        resetUrl:
          "https://gudgide.firebaseapp.com/__/auth/action?mode=resetPassword&oobCode=PREVIEW",
        expiresMinutes: 60,
      }),
      subjectPrefix: "[preview · password-reset] ",
    },
    {
      key: "email-change",
      ...buildEmailChangeEmail({
        currentEmail: "customer@example.com",
        newEmail: "customer.new@example.com",
        verifyUrl:
          "https://gudgide.firebaseapp.com/__/auth/action?mode=verifyAndChangeEmail&oobCode=PREVIEW",
      }),
      subjectPrefix: "[preview · email-change] ",
    },
    {
      key: "account-deletion",
      ...buildAccountDeletionCoolingOffEmail({
        email: "customer@example.com",
        dueLabel: "on 19 Dec 2026 (UTC)",
        requestId: "preview-request",
        contactPreference: "phone",
        phone: "+447700900123",
      }),
      subjectPrefix: "[preview · account-deletion] ",
    },
    {
      key: "plan-expiry-renew",
      ...buildPlanExpiryReminderEmail({
        email: "customer@example.com",
        expiresLabel: "on 11 December 2026 (UTC)",
      }),
      subjectPrefix: "[preview · plan-expiry] ",
    },
    {
      key: "account-deletion-ops",
      ...buildAccountDeletionOpsReportEmail({
        requestId: "preview-request",
        uid: "preview-uid",
        fullLegalName: "Smoke Tester",
        email: "customer@example.com",
        phone: "+447700900123",
        contactPreference: "phone",
        reasonLabel: "It costs too much",
        reasonDetail: "Preview survey answer.",
        dueLabel: "on 19 Dec 2026 (UTC)",
      }),
      subjectPrefix: "",
    },
    {
      key: "otp-ops",
      ...buildOtpOpsReportEmail({
        uid: "preview-uid",
        email: "customer@example.com",
        firstName: "Ada",
        pathway: "students",
        corridor: "nigeria",
      }),
      subjectPrefix: "",
    },
    {
      key: "signup-ops",
      ...buildSignupOpsReportEmail({
        uid: "preview-uid",
        email: "customer@example.com",
        firstName: "Ada",
        pathway: "students",
        corridor: "nigeria",
      }),
      subjectPrefix: "",
    },
    {
      key: "payment-ops",
      ...buildPaymentOpsReportEmail({
        uid: "preview-uid",
        email: "customer@example.com",
        product: "gudgide_plus_monthly",
        status: "recorded",
        gateway: "nigeria",
        currency: "NGN",
        amountMinor: 750000,
      }),
      subjectPrefix: "",
    },
    {
      key: "alert",
      ...buildAlertEmail({
        kind: "escalation",
        reason: "preview_smoke",
        uid: "preview-uid",
        escalationId: `esc-preview-${code}`,
        snippet: "Branded alert template preview for team inbox review.",
      }),
      subjectPrefix: "",
    },
    {
      key: "alert_corpus",
      ...buildAlertEmail({
        kind: "escalation",
        reason: "corpus_change_tier1",
        escalationId: `esc-corpus-${code}`,
        title: "Get your fingerprints and photo taken (biometric residence)",
        documentId: "govuk-biometrics",
        sourceUrl: "https://www.gov.uk/biometric-residence-permits",
        plainEnglish:
          "An official guidance page we use for advice has changed: “Get your fingerprints and photo taken (biometric residence)”. We have not updated the app yet — chat still uses the last approved version until a staff member reviews this.",
        changeSummary:
          "The page text length changed by about +120 characters. Preview of the new page text: “Book your biometrics appointment…”",
        whatYouCanDo:
          "In Admin → Knowledge reviews: choose Approve to use the new page, or Leave for now to keep the current approved version.",
      }),
      subjectPrefix: "",
    },
    {
      key: "feedback",
      ...buildFeedbackOpsReportEmail({
        kind: "feedback",
        menu: "Help & Support",
        note: "Branded feedback ops preview for team inbox review.",
        feedbackId: `fb-preview-${code}`,
        user: {
          uid: "preview-uid",
          fullLegalName: "Smoke Tester",
          email: to,
          phoneUk: "+447700900123",
          corridor: "uk",
          pathway: "student",
          identityLevel: 100,
          planTier: "free",
        },
      }),
      subjectPrefix: "",
    },
  ];

  const results = [];
  for (const msg of messages) {
    const meta = await sendMail({
      mailPass: pass,
      to,
      subject: `${msg.subjectPrefix}${msg.subject}`,
      text: msg.text,
      html: msg.html,
      attachments: msg.attachments,
      // Why: To is already the reporting inbox — avoid BCC self.
      bccReporting: to !== REPORTING_EMAIL.toLowerCase(),
    });
    results.push({
      key: msg.key,
      subject: `${msg.subjectPrefix}${msg.subject}`,
      messageId: meta.messageId,
      accepted: meta.accepted,
    });
    console.log("Sent", msg.key, meta.messageId);
  }

  console.log(JSON.stringify({ ok: true, to, results }, null, 2));
}

main().catch((err) => {
  console.error("Smoke-all failed:", err?.message || err);
  process.exit(1);
});
