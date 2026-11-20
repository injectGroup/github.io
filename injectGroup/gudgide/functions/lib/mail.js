/**
 * Outbound mail for registration OTP + ops smoke tests.
 * Why: match injectWebApp Gmail App Password SMTP (Trigger Email extension sunsets).
 * SMTP auth mailbox may differ from the reporting inbox (Gmail rejects self-mail
 * and team@gudgide.com may not have an App Password yet).
 * Reporting inbox: team@gudgide.com (BCC on user OTP when recipient differs).
 */
const nodemailer = require("nodemailer");

const REPORTING_EMAIL = "team@gudgide.com";
/** Workspace mailbox that holds MAIL_PASS (currently injectgroup App Password). */
const MAIL_USER = process.env.MAIL_USER || "team@injectgroup.com";
/** Visible From — keep aligned with SMTP user so Gmail accepts the send. */
const MAIL_FROM =
  process.env.MAIL_FROM || `gudgide <${MAIL_USER}>`;
const SMTP_HOST = process.env.SMTP_HOST || "smtp.gmail.com";
const SMTP_PORT = Number(process.env.SMTP_PORT || 465);
const SMTP_SECURE =
  process.env.SMTP_SECURE !== undefined
    ? process.env.SMTP_SECURE === "true"
    : SMTP_PORT === 465;

function normalizePass(raw) {
  return String(raw || "").replace(/[\s"']/g, "");
}

/**
 * @param {string} mailPassValue App password / SMTP password
 * @returns {import("nodemailer").Transporter}
 */
function createTransporter(mailPassValue) {
  const pass = normalizePass(mailPassValue);
  if (!pass) {
    throw new Error("mail_pass_missing");
  }
  return nodemailer.createTransport({
    host: SMTP_HOST,
    port: SMTP_PORT,
    secure: SMTP_SECURE,
    auth: {
      user: MAIL_USER,
      pass,
    },
  });
}

/**
 * @param {{
 *   mailPass: string,
 *   to: string,
 *   subject: string,
 *   text: string,
 *   html?: string,
 *   attachments?: import("nodemailer").SendMailOptions["attachments"],
 *   bccReporting?: boolean,
 *   priority?: "high" | "normal" | "low",
 * }} opts
 */
async function sendMail(opts) {
  const transporter = createTransporter(opts.mailPass);
  const to = String(opts.to || "").trim().toLowerCase();
  if (!to) {
    throw new Error("mail_to_missing");
  }

  const bcc =
    opts.bccReporting !== false &&
    REPORTING_EMAIL.toLowerCase() !== to
      ? REPORTING_EMAIL
      : undefined;

  const info = await transporter.sendMail({
    from: MAIL_FROM,
    to,
    bcc,
    subject: opts.subject,
    text: opts.text,
    // Why: ops reports that need a human fast set the standard high-priority headers.
    ...(opts.priority ? { priority: opts.priority } : {}),
    ...(opts.html ? { html: opts.html } : {}),
    ...(opts.attachments?.length ? { attachments: opts.attachments } : {}),
  });

  return {
    messageId: info.messageId || null,
    accepted: info.accepted || [],
    rejected: info.rejected || [],
    reportingEmail: REPORTING_EMAIL,
    bccApplied: Boolean(bcc),
  };
}

async function verifySmtp(mailPassValue) {
  const transporter = createTransporter(mailPassValue);
  await transporter.verify();
  return { ok: true, user: MAIL_USER, host: SMTP_HOST };
}

module.exports = {
  REPORTING_EMAIL,
  MAIL_USER,
  MAIL_FROM,
  createTransporter,
  sendMail,
  verifySmtp,
};
