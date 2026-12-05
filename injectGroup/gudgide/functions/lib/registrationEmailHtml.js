/**
 * Branded registration confirmation email (HTML + text + CID assets).
 * Why: first OTP mail is a brand moment; plain text alone is hard to copy on mobile.
 * Pathway-aware copy (diaspora categories) + gold brand palette from GudGideColors.
 * Email clients block JS clipboard — large selectable digits + copy-icon affordance.
 */
const path = require("path");
const fs = require("fs");

const ASSET_DIR = path.join(__dirname, "..", "assets", "email");
const APP_URL = "https://gudgide.web.app";
const SUPPORT_EMAIL = "support@gudgide.com";
const SITE_URL = "https://gudgide.com";

/** Match lib/core/theme.dart GudGideColors (email-safe hex). */
const GOLD = {
  primary: "#7B5800",
  bright: "#B48307",
  cream: "#F7F0E7",
  creamDeep: "#F6E0BB",
  wash: "#EDE4D6",
  ink: "#1E1B16",
  muted: "#6C5C3F",
  softText: "#C9BBA8",
};

const CID = {
  logo: "gudgide-logo@cid",
  // Why: a confirmation code is a security mail, so it uses the guardian hero
  // (see HERO_VARIANTS.security in brandedEmail.js), not the cube bots.
  hero: "gudgide-warriors-hero@cid",
  copy: "gudgide-copy-icon@cid",
};

/**
 * Pathway keys mirror Flutter `MigrationPathway.name`.
 * Default is diaspora — gudgide is not student-only.
 */
/** Brand voice is always diaspora; pathway only tunes the pitch section + meta label. */
const DIASPORA_CREW = "Your diaspora journey crew is ready.";

const PATHWAY_COPY = {
  students: {
    label: "Student",
    journeyNoun: "diaspora journey",
    crewLine: DIASPORA_CREW,
    loveHeadline: "Support for the student path",
    pitch:
      "AI and community support for visas, housing, banking, and settling in — with people who get the student path.",
  },
  workers: {
    label: "Worker",
    journeyNoun: "diaspora journey",
    crewLine: DIASPORA_CREW,
    loveHeadline: "Support for workers abroad",
    pitch:
      "AI and community support for work visas, housing, banking, and thriving abroad — with peers on the same path.",
  },
  asylum: {
    label: "Asylum / Humanitarian",
    journeyNoun: "diaspora journey",
    crewLine: DIASPORA_CREW,
    loveHeadline: "Support for protection pathways",
    pitch:
      "AI and community support for protection pathways, housing, and settling in — with careful, compassionate guidance.",
  },
  family: {
    label: "Family / Dependant",
    journeyNoun: "diaspora journey",
    crewLine: DIASPORA_CREW,
    loveHeadline: "Support for families abroad",
    pitch:
      "AI and community support for dependants, reunions, housing, and settling in — together with people who understand.",
  },
  visitors: {
    label: "Visitor",
    journeyNoun: "diaspora journey",
    crewLine: DIASPORA_CREW,
    loveHeadline: "Support for visitors",
    pitch:
      "AI and community support for short stays, business trips, and arriving prepared — with tips that travel with you.",
  },
  temporaryReligious: {
    label: "Temporary / Religious worker",
    journeyNoun: "diaspora journey",
    crewLine: DIASPORA_CREW,
    loveHeadline: "Support for temporary workers",
    pitch:
      "AI and community support for temporary and religious work stays — practical help for life abroad.",
  },
  innovator: {
    label: "Innovator / Scale-up",
    journeyNoun: "diaspora journey",
    crewLine: DIASPORA_CREW,
    loveHeadline: "Support for founders abroad",
    pitch:
      "AI and community support for Innovator and Scale-up paths — networks, settling in, and building abroad.",
  },
  ancestryYms: {
    label: "Ancestry / Youth Mobility",
    journeyNoun: "diaspora journey",
    crewLine: DIASPORA_CREW,
    loveHeadline: "Support for YMS & ancestry travellers",
    pitch:
      "AI and community support for Ancestry and Youth Mobility — arrive ready, live well, stay connected.",
  },
  britishcitizen: {
    label: "British citizen / repatriation",
    journeyNoun: "citizen relocation journey",
    crewLine: "Your citizen relocation crew is ready.",
    loveHeadline: "Support for British citizens relocating",
    pitch:
      "AI and community support for passport travel rules, tax residency, shipping, housing, and settling in — without visa-route noise.",
  },
  other: {
    label: "Diaspora",
    journeyNoun: "diaspora journey",
    crewLine: DIASPORA_CREW,
    loveHeadline: "Why the diaspora loves gudgide",
    pitch:
      "AI and community support across every pathway — visas, housing, banking, and thriving abroad.",
  },
};

const DEFAULT_PATHWAY = PATHWAY_COPY.other;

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

function resolvePathwayCopy(pathway) {
  const key = String(pathway || "")
    .trim()
    .toLowerCase();
  if (key && PATHWAY_COPY[key]) return PATHWAY_COPY[key];
  return DEFAULT_PATHWAY;
}

function emailAttachments() {
  const files = [
    { filename: "gudgide_logo.png", cid: CID.logo, contentType: "image/png" },
    {
      filename: "gudgide-email-warriors-hero.jpg",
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
 * @param {{
 *   code: string,
 *   email?: string,
 *   firstName?: string,
 *   pathway?: string,
 *   expiresMinutes?: number,
 * }} opts
 */
function buildRegistrationConfirmationEmail(opts) {
  const code = String(opts.code || "").replace(/\D/g, "").slice(0, 6);
  const grouped = formatCodeGroups(code);
  const safeCode = escapeHtml(code);
  const safeGrouped = escapeHtml(grouped);
  const expiresMinutes = Number(opts.expiresMinutes || 15);
  const name = String(opts.firstName || "").trim();
  const pathway = resolvePathwayCopy(opts.pathway);
  const helloText = name ? `Welcome, ${name}` : "Welcome to gudgide";
  const helloHtml = name
    ? `Welcome, ${escapeHtml(name)}`
    : "Welcome to gudgide";
  const emailLine = opts.email
    ? `Sent to ${escapeHtml(String(opts.email).trim().toLowerCase())}`
    : "Your registration confirmation";
  const journeyNoun = pathway.journeyNoun;
  const crewLine = pathway.crewLine;
  const loveHeadline = pathway.loveHeadline;
  const pitch = pathway.pitch;

  const subject = `Welcome to gudgide — your confirmation number is ${code}`;

  const text = [
    helloText,
    "",
    `${crewLine} You're one step away from your ${journeyNoun}.`,
    "",
    `Your confirmation number: ${code}`,
    `(Tip: select the digits and copy — it expires in ${expiresMinutes} minutes.)`,
    "",
    "What you can do next in gudgide:",
    "- Community and experts always happy to help",
    "- Live and thrive abroad: get access to important information and support you need to succeed abroad",
    "- Stay protected under UK law and our policies",
    "",
    `Open the app: ${APP_URL}`,
    `Need help? ${SUPPORT_EMAIL}`,
    "",
    "—",
    "gudgide · AI and community powered support for the diaspora",
    "You're protected by UK law and our policies.",
    SITE_URL,
  ].join("\n");

  const html = `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <meta name="color-scheme" content="light">
  <title>${escapeHtml(subject)}</title>
  <style type="text/css">
    /* Why: many clients force default blue links on dark gold/ink panels. */
    .gg-hl a, .gg-ft a { color: #ffffff !important; text-decoration: underline !important; }
  </style>
</head>
<body style="margin:0;padding:0;background:${GOLD.cream};color:${GOLD.ink};font-family:Georgia,'Times New Roman',serif;">
  <div style="display:none;max-height:0;overflow:hidden;opacity:0;">
    Your gudgide confirmation number is ${safeCode}. It expires in ${expiresMinutes} minutes.
  </div>
  <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="background:${GOLD.cream};padding:24px 12px;">
    <tr>
      <td align="center">
        <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="max-width:600px;background:#ffffff;border-radius:20px;overflow:hidden;border:1px solid ${GOLD.wash};">
          <tr>
            <td style="padding:28px 28px 8px 28px;text-align:center;background:linear-gradient(180deg,${GOLD.creamDeep} 0%,#ffffff 100%);">
              <img src="cid:${CID.logo}" width="56" height="56" alt="gudgide" style="display:inline-block;border:0;border-radius:14px;">
              <p style="margin:14px 0 0 0;font-family:Arial,Helvetica,sans-serif;font-size:13px;letter-spacing:0.18em;text-transform:uppercase;color:${GOLD.primary};font-weight:700;">gudgide</p>
            </td>
          </tr>
          <tr>
            <td style="padding:8px 20px 0 20px;">
              <img src="cid:${CID.hero}" width="560" alt="gudgide guardian shapes dressed as African warriors with shields and spears, protecting your account" style="display:block;width:100%;max-width:560px;height:auto;border:0;border-radius:16px;">
            </td>
          </tr>
          <tr>
            <td style="padding:28px 28px 8px 28px;text-align:center;">
              <h1 style="margin:0;font-size:40px;line-height:1.1;letter-spacing:-0.03em;color:${GOLD.ink};font-weight:700;">
                ${helloHtml}!
              </h1>
              <p style="margin:16px 0 0 0;font-family:Arial,Helvetica,sans-serif;font-size:18px;line-height:1.45;color:${GOLD.muted};">
                ${escapeHtml(crewLine)} Confirm your email with the number below.
              </p>
              <p style="margin:10px 0 0 0;font-family:Arial,Helvetica,sans-serif;font-size:13px;color:#807667;">
                ${emailLine}${
                  opts.pathway
                    ? ` · ${escapeHtml(pathway.label)} pathway`
                    : ""
                }
              </p>
            </td>
          </tr>
          <tr>
            <td style="padding:20px 28px 8px 28px;">
              <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="background:${GOLD.primary};border-radius:18px;">
                <tr>
                  <td class="gg-hl" style="padding:22px 20px;text-align:center;">
                    <p style="margin:0;font-family:Arial,Helvetica,sans-serif;font-size:12px;letter-spacing:0.16em;text-transform:uppercase;color:${GOLD.creamDeep};font-weight:700;">
                      Confirmation number
                    </p>
                    <p style="margin:14px 0 0 0;font-family:'SF Mono',Menlo,Consolas,monospace;font-size:44px;line-height:1;letter-spacing:0.22em;color:#ffffff;font-weight:700;-webkit-user-select:all;user-select:all;">
                      ${safeGrouped}
                    </p>
                    <table role="presentation" cellpadding="0" cellspacing="0" border="0" align="center" style="margin:18px auto 0 auto;background:${GOLD.bright};border-radius:999px;">
                      <tr>
                        <td style="padding:10px 18px;">
                          <img src="cid:${CID.copy}" width="18" height="18" alt="" style="vertical-align:middle;border:0;margin-right:8px;">
                          <span style="font-family:Arial,Helvetica,sans-serif;font-size:14px;color:#ffffff;font-weight:600;vertical-align:middle;">
                            Select digits · long-press to copy · ${safeCode}
                          </span>
                        </td>
                      </tr>
                    </table>
                    <p style="margin:14px 0 0 0;font-family:Arial,Helvetica,sans-serif;font-size:13px;color:${GOLD.creamDeep};">
                      Expires in ${expiresMinutes} minutes · enter it in the gudgide app
                    </p>
                  </td>
                </tr>
              </table>
            </td>
          </tr>
          <tr>
            <td style="padding:28px 28px 8px 28px;">
              <h2 style="margin:0;font-size:24px;line-height:1.25;color:${GOLD.ink};letter-spacing:-0.02em;">
                ${escapeHtml(loveHeadline)}
              </h2>
              <p style="margin:10px 0 0 0;font-family:Arial,Helvetica,sans-serif;font-size:15px;line-height:1.55;color:${GOLD.muted};">
                ${escapeHtml(pitch)}
              </p>
            </td>
          </tr>
          <tr>
            <td style="padding:12px 28px 8px 28px;">
              <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0">
                <tr>
                  <td width="33%" valign="top" style="padding:8px;font-family:Arial,Helvetica,sans-serif;">
                    <p style="margin:0;font-size:15px;font-weight:700;color:${GOLD.primary};">Ask anything</p>
                    <p style="margin:6px 0 0 0;font-size:13px;line-height:1.45;color:#807667;">Community and experts always happy to help</p>
                  </td>
                  <td width="33%" valign="top" style="padding:8px;font-family:Arial,Helvetica,sans-serif;">
                    <p style="margin:0;font-size:15px;font-weight:700;color:${GOLD.primary};">Live and thrive abroad</p>
                    <p style="margin:6px 0 0 0;font-size:13px;line-height:1.45;color:#807667;">Get access to important information and support you need to succeed abroad</p>
                  </td>
                  <td width="33%" valign="top" style="padding:8px;font-family:Arial,Helvetica,sans-serif;">
                    <p style="margin:0;font-size:15px;font-weight:700;color:${GOLD.primary};">Stay protected</p>
                    <p style="margin:6px 0 0 0;font-size:13px;line-height:1.45;color:#807667;">You're protected by UK law and our policies</p>
                  </td>
                </tr>
              </table>
            </td>
          </tr>
          <tr>
            <td style="padding:20px 28px 28px 28px;text-align:center;">
              <a href="${APP_URL}" style="display:inline-block;background:${GOLD.primary};color:#ffffff;font-family:Arial,Helvetica,sans-serif;font-size:16px;font-weight:700;text-decoration:none;padding:14px 28px;border-radius:999px;">
                Open gudgide
              </a>
              <p style="margin:16px 0 0 0;font-family:Arial,Helvetica,sans-serif;font-size:13px;color:#807667;">
                Already in the app? Paste your confirmation number to continue.
              </p>
            </td>
          </tr>
          <tr>
            <td class="gg-ft" style="padding:24px 28px;background:${GOLD.ink};text-align:center;">
              <p style="margin:0;font-family:Arial,Helvetica,sans-serif;font-size:14px;font-weight:700;color:#ffffff;">
                gudgide
              </p>
              <p style="margin:10px 0 0 0;font-family:Arial,Helvetica,sans-serif;font-size:12px;line-height:1.55;color:${GOLD.softText};">
                AI and community powered support for the diaspora.<br>
                You're protected by UK law and our policies.
              </p>
              <p style="margin:14px 0 0 0;font-family:Arial,Helvetica,sans-serif;font-size:12px;line-height:1.7;color:#ffffff;">
                <a href="${APP_URL}" style="color:#ffffff;text-decoration:underline;"><span style="color:#ffffff;text-decoration:underline;">App</span></a>
                &nbsp;·&nbsp;
                <a href="${SITE_URL}" style="color:#ffffff;text-decoration:underline;"><span style="color:#ffffff;text-decoration:underline;">gudgide.com</span></a>
                &nbsp;·&nbsp;
                <a href="mailto:${SUPPORT_EMAIL}" style="color:#ffffff;text-decoration:underline;"><span style="color:#ffffff;text-decoration:underline;">${SUPPORT_EMAIL}</span></a>
              </p>
              <p style="margin:14px 0 0 0;font-family:Arial,Helvetica,sans-serif;font-size:11px;color:#9A9184;">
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
    pathwayKey: String(opts.pathway || "other").trim().toLowerCase() || "other",
  };
}

/**
 * Sign-in confirmation (login email OTP) — same branded shell, different copy.
 *
 * @param {{
 *   code: string,
 *   email?: string,
 *   firstName?: string,
 *   expiresMinutes?: number,
 * }} opts
 */
function buildLoginConfirmationEmail(opts) {
  const code = String(opts.code || "").replace(/\D/g, "").slice(0, 6);
  const grouped = formatCodeGroups(code);
  const safeCode = escapeHtml(code);
  const safeGrouped = escapeHtml(grouped);
  const expiresMinutes = Number(opts.expiresMinutes || 15);
  const name = String(opts.firstName || "").trim();
  const helloText = name ? `Hi ${name}` : "Sign-in confirmation";
  const helloHtml = name ? `Hi ${escapeHtml(name)}` : "Sign-in confirmation";
  const emailLine = opts.email
    ? `Sent to ${escapeHtml(String(opts.email).trim().toLowerCase())}`
    : "Your sign-in confirmation";

  const subject = `gudgide sign-in code: ${code}`;

  const text = [
    helloText,
    "",
    "Someone is signing in to your gudgide account. Confirm with this number:",
    "",
    `Your confirmation number: ${code}`,
    `(Tip: select the digits and copy — it expires in ${expiresMinutes} minutes.)`,
    "",
    "If this was not you, change your password in Settings and contact support.",
    "",
    `Open the app: ${APP_URL}`,
    `Need help? ${SUPPORT_EMAIL}`,
    "",
    "—",
    "gudgide · AI and community powered support for the diaspora",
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
<body style="margin:0;padding:0;background:${GOLD.cream};color:${GOLD.ink};font-family:Georgia,'Times New Roman',serif;">
  <div style="display:none;max-height:0;overflow:hidden;opacity:0;">
    Your gudgide sign-in code is ${safeCode}. It expires in ${expiresMinutes} minutes.
  </div>
  <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="background:${GOLD.cream};padding:24px 12px;">
    <tr>
      <td align="center">
        <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="max-width:600px;background:#ffffff;border-radius:20px;overflow:hidden;border:1px solid ${GOLD.wash};">
          <tr>
            <td style="padding:28px 28px 8px 28px;text-align:center;background:linear-gradient(180deg,${GOLD.creamDeep} 0%,#ffffff 100%);">
              <img src="cid:${CID.logo}" width="56" height="56" alt="gudgide" style="display:inline-block;border:0;border-radius:14px;">
              <p style="margin:14px 0 0 0;font-family:Arial,Helvetica,sans-serif;font-size:13px;letter-spacing:0.18em;text-transform:uppercase;color:${GOLD.primary};font-weight:700;">gudgide</p>
            </td>
          </tr>
          <tr>
            <td style="padding:8px 20px 0 20px;">
              <img src="cid:${CID.hero}" width="560" alt="gudgide guardian shapes protecting your account" style="display:block;width:100%;max-width:560px;height:auto;border:0;border-radius:16px;">
            </td>
          </tr>
          <tr>
            <td style="padding:28px 28px 8px 28px;text-align:center;">
              <h1 style="margin:0;font-size:36px;line-height:1.1;letter-spacing:-0.03em;color:${GOLD.ink};font-weight:700;">
                ${helloHtml}
              </h1>
              <p style="margin:16px 0 0 0;font-family:Arial,Helvetica,sans-serif;font-size:18px;line-height:1.45;color:${GOLD.muted};">
                Enter this number in the app to finish signing in.
              </p>
              <p style="margin:10px 0 0 0;font-family:Arial,Helvetica,sans-serif;font-size:13px;color:#807667;">
                ${emailLine}
              </p>
            </td>
          </tr>
          <tr>
            <td style="padding:8px 28px 28px 28px;" align="center">
              <div style="display:inline-block;background:${GOLD.primary};color:#ffffff;border-radius:16px;padding:20px 28px;font-family:'SF Mono',Menlo,Consolas,monospace;font-size:36px;letter-spacing:0.28em;font-weight:700;user-select:all;-webkit-user-select:all;">
                ${safeGrouped}
              </div>
              <p style="margin:14px 0 0 0;font-family:Arial,Helvetica,sans-serif;font-size:13px;color:#807667;">
                Expires in ${expiresMinutes} minutes · Digits only: ${safeCode}
              </p>
            </td>
          </tr>
          <tr>
            <td style="padding:0 28px 28px 28px;font-family:Arial,Helvetica,sans-serif;font-size:13px;line-height:1.5;color:#807667;text-align:center;">
              If you did not try to sign in, change your password and contact ${SUPPORT_EMAIL}.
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
  buildLoginConfirmationEmail,
  emailAttachments,
  resolvePathwayCopy,
  PATHWAY_COPY,
  CID,
  APP_URL,
  SUPPORT_EMAIL,
  GOLD,
};
