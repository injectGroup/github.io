/**
 * Branded registration confirmation email (HTML + text + CID assets).
 * Why: first OTP mail is a brand moment; plain text alone is hard to copy on mobile.
 * Email clients block JS clipboard — large selectable digits + copy-icon affordance.
 */
const path = require("path");
const fs = require("fs");

const ASSET_DIR = path.join(__dirname, "..", "assets", "email");
const APP_URL = "https://gudgide.web.app";
const SUPPORT_EMAIL = "support@gudgide.com";
const SITE_URL = "https://gudgide.com";

const CID = {
  logo: "gudgide-logo@cid",
  hero: "gudgide-bots-hero@cid",
  copy: "gudgide-copy-icon@cid",
};

function escapeHtml(value) {
  return String(value || "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;");
}

function formatCodeGroups(code) {
  const digits = String(code || "").replace(/\D/g, "").slice(0, 6);
  if (digits.length !== 6) return digits;
  return `${digits.slice(0, 3)} ${digits.slice(3)}`;
}

function emailAttachments() {
  const files = [
    { filename: "gudgide_logo.png", cid: CID.logo, contentType: "image/png" },
    {
      filename: "gudgide-email-bots-hero.jpg",
      cid: CID.hero,
      contentType: "image/jpeg",
    },
    {
      filename: "gudgide-email-copy-icon.png",
      cid: CID.copy,
      contentType: "image/png",
    },
  ];
  return files.map((f) => {
    const filePath = path.join(ASSET_DIR, f.filename);
    if (!fs.existsSync(filePath)) {
      throw new Error(`email_asset_missing:${f.filename}`);
    }
    return {
      filename: f.filename,
      path: filePath,
      cid: f.cid,
      contentType: f.contentType,
      contentDisposition: "inline",
    };
  });
}

/**
 * @param {{ code: string, email?: string, firstName?: string, expiresMinutes?: number }} opts
 */
function buildRegistrationConfirmationEmail(opts) {
  const code = String(opts.code || "").replace(/\D/g, "").slice(0, 6);
  const grouped = formatCodeGroups(code);
  const safeCode = escapeHtml(code);
  const safeGrouped = escapeHtml(grouped);
  const expiresMinutes = Number(opts.expiresMinutes || 15);
  const name = String(opts.firstName || "").trim();
  const helloText = name ? `Welcome, ${name}` : "Welcome to gudgide";
  const helloHtml = name ? `Welcome, ${escapeHtml(name)}` : "Welcome to gudgide";
  const emailLine = opts.email
    ? `Sent to ${escapeHtml(String(opts.email).trim().toLowerCase())}`
    : "Your registration confirmation";

  const subject = `Welcome to gudgide — your confirmation number is ${code}`;

  const text = [
    helloText,
    "",
    "You're one step away from your UK–Nigeria student guide.",
    "",
    `Your confirmation number: ${code}`,
    `(Tip: select the digits and copy — it expires in ${expiresMinutes} minutes.)`,
    "",
    "What you can do next in gudgide:",
    "- Chat with General AI for visa, housing, and arrival questions",
    "- Discover trusted services near your campus corridor",
    "- Meet your journey guide and complete identity at your pace",
    "",
    `Open the app: ${APP_URL}`,
    `Need help? ${SUPPORT_EMAIL}`,
    "",
    "—",
    "gudgide · trading name of Recapture Me Ltd (UK) / RECAPTURE LTD (Nigeria)",
    SITE_URL,
  ].join("\n");

  const html = `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <meta name="color-scheme" content="light">
  <title>${escapeHtml(subject)}</title>
</head>
<body style="margin:0;padding:0;background:#f0f9f8;color:#0f172a;font-family:Georgia,'Times New Roman',serif;">
  <div style="display:none;max-height:0;overflow:hidden;opacity:0;">
    Your gudgide confirmation number is ${safeCode}. It expires in ${expiresMinutes} minutes.
  </div>
  <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="background:#f0f9f8;padding:24px 12px;">
    <tr>
      <td align="center">
        <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="max-width:600px;background:#ffffff;border-radius:20px;overflow:hidden;border:1px solid #cce8e4;">
          <tr>
            <td style="padding:28px 28px 8px 28px;text-align:center;background:linear-gradient(180deg,#ecfdf9 0%,#ffffff 100%);">
              <img src="cid:${CID.logo}" width="56" height="56" alt="gudgide" style="display:inline-block;border:0;border-radius:14px;">
              <p style="margin:14px 0 0 0;font-family:Arial,Helvetica,sans-serif;font-size:13px;letter-spacing:0.18em;text-transform:uppercase;color:#0f766e;font-weight:700;">gudgide</p>
            </td>
          </tr>
          <tr>
            <td style="padding:8px 20px 0 20px;">
              <img src="cid:${CID.hero}" width="560" alt="Colourful gudgide guide bots welcoming you" style="display:block;width:100%;max-width:560px;height:auto;border:0;border-radius:16px;">
            </td>
          </tr>
          <tr>
            <td style="padding:28px 28px 8px 28px;text-align:center;">
              <h1 style="margin:0;font-size:40px;line-height:1.1;letter-spacing:-0.03em;color:#0f172a;font-weight:700;">
                ${helloHtml}!
              </h1>
              <p style="margin:16px 0 0 0;font-family:Arial,Helvetica,sans-serif;font-size:18px;line-height:1.45;color:#334155;">
                Your student journey crew is ready. Confirm your email with the number below.
              </p>
              <p style="margin:10px 0 0 0;font-family:Arial,Helvetica,sans-serif;font-size:13px;color:#64748b;">
                ${emailLine}
              </p>
            </td>
          </tr>
          <tr>
            <td style="padding:20px 28px 8px 28px;">
              <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="background:#0f766e;border-radius:18px;">
                <tr>
                  <td style="padding:22px 20px;text-align:center;">
                    <p style="margin:0;font-family:Arial,Helvetica,sans-serif;font-size:12px;letter-spacing:0.16em;text-transform:uppercase;color:#99f6e4;font-weight:700;">
                      Confirmation number
                    </p>
                    <p style="margin:14px 0 0 0;font-family:'SF Mono',Menlo,Consolas,monospace;font-size:44px;line-height:1;letter-spacing:0.22em;color:#ffffff;font-weight:700;-webkit-user-select:all;user-select:all;">
                      ${safeGrouped}
                    </p>
                    <table role="presentation" cellpadding="0" cellspacing="0" border="0" align="center" style="margin:18px auto 0 auto;background:#0d9488;border-radius:999px;">
                      <tr>
                        <td style="padding:10px 18px;">
                          <img src="cid:${CID.copy}" width="18" height="18" alt="" style="vertical-align:middle;border:0;margin-right:8px;">
                          <span style="font-family:Arial,Helvetica,sans-serif;font-size:14px;color:#ecfdf9;font-weight:600;vertical-align:middle;">
                            Select digits · long-press to copy · ${safeCode}
                          </span>
                        </td>
                      </tr>
                    </table>
                    <p style="margin:14px 0 0 0;font-family:Arial,Helvetica,sans-serif;font-size:13px;color:#ccfbf1;">
                      Expires in ${expiresMinutes} minutes · enter it in the gudgide app
                    </p>
                  </td>
                </tr>
              </table>
            </td>
          </tr>
          <tr>
            <td style="padding:28px 28px 8px 28px;">
              <h2 style="margin:0;font-size:24px;line-height:1.25;color:#0f172a;letter-spacing:-0.02em;">
                Why students love gudgide
              </h2>
              <p style="margin:10px 0 0 0;font-family:Arial,Helvetica,sans-serif;font-size:15px;line-height:1.55;color:#475569;">
                Trusted UK–Nigeria guidance for visas, housing, banking, and settling in — with a human handoff when advice gets personal.
              </p>
            </td>
          </tr>
          <tr>
            <td style="padding:12px 28px 8px 28px;">
              <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0">
                <tr>
                  <td width="33%" valign="top" style="padding:8px;font-family:Arial,Helvetica,sans-serif;">
                    <p style="margin:0;font-size:15px;font-weight:700;color:#0f766e;">Ask anything</p>
                    <p style="margin:6px 0 0 0;font-size:13px;line-height:1.45;color:#64748b;">General AI grounded on official sources.</p>
                  </td>
                  <td width="33%" valign="top" style="padding:8px;font-family:Arial,Helvetica,sans-serif;">
                    <p style="margin:0;font-size:15px;font-weight:700;color:#0f766e;">Discover nearby</p>
                    <p style="margin:6px 0 0 0;font-size:13px;line-height:1.45;color:#64748b;">Services and meet-ups by corridor.</p>
                  </td>
                  <td width="33%" valign="top" style="padding:8px;font-family:Arial,Helvetica,sans-serif;">
                    <p style="margin:0;font-size:15px;font-weight:700;color:#0f766e;">Stay protected</p>
                    <p style="margin:6px 0 0 0;font-size:13px;line-height:1.45;color:#64748b;">UK &amp; Nigeria registered operators.</p>
                  </td>
                </tr>
              </table>
            </td>
          </tr>
          <tr>
            <td style="padding:20px 28px 28px 28px;text-align:center;">
              <a href="${APP_URL}" style="display:inline-block;background:#0f766e;color:#ffffff;font-family:Arial,Helvetica,sans-serif;font-size:16px;font-weight:700;text-decoration:none;padding:14px 28px;border-radius:999px;">
                Open gudgide
              </a>
              <p style="margin:16px 0 0 0;font-family:Arial,Helvetica,sans-serif;font-size:13px;color:#64748b;">
                Already in the app? Paste your confirmation number to continue.
              </p>
            </td>
          </tr>
          <tr>
            <td style="padding:24px 28px;background:#0b1220;text-align:center;">
              <p style="margin:0;font-family:Arial,Helvetica,sans-serif;font-size:14px;font-weight:700;color:#ffffff;">
                gudgide
              </p>
              <p style="margin:10px 0 0 0;font-family:Arial,Helvetica,sans-serif;font-size:12px;line-height:1.55;color:#94a3b8;">
                Trading name of Recapture Me Ltd (United Kingdom) and RECAPTURE LTD (Nigeria).<br>
                Student guidance · not personalised immigration or legal advice.
              </p>
              <p style="margin:14px 0 0 0;font-family:Arial,Helvetica,sans-serif;font-size:12px;line-height:1.7;color:#cbd5e1;">
                <a href="${APP_URL}" style="color:#5eead4;text-decoration:none;">App</a>
                &nbsp;·&nbsp;
                <a href="${SITE_URL}" style="color:#5eead4;text-decoration:none;">gudgide.com</a>
                &nbsp;·&nbsp;
                <a href="mailto:${SUPPORT_EMAIL}" style="color:#5eead4;text-decoration:none;">${SUPPORT_EMAIL}</a>
              </p>
              <p style="margin:14px 0 0 0;font-family:Arial,Helvetica,sans-serif;font-size:11px;color:#64748b;">
                You received this because someone started a gudgide account with this address.
                If that wasn’t you, ignore this email or contact support.
              </p>
            </td>
          </tr>
        </table>
      </td>
    </tr>
  </table>
</body>
</html>`;

  return {
    subject,
    text,
    html,
    attachments: emailAttachments(),
  };
}

module.exports = {
  buildRegistrationConfirmationEmail,
  emailAttachments,
  CID,
  APP_URL,
  SUPPORT_EMAIL,
};
