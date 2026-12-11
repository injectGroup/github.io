/**
 * Shared gold branded HTML shell + event templates (signup, payment, alerts).
 * Why: every important outbound mail should match registration brand + report to team@.
 * Logo asset: filled holding-hands mark on black tile (`assets/email/gudgide_logo.png`).
 */
const path = require("path");
const fs = require("fs");
const { phoneTail } = require("./deletionSurvey");

const ASSET_DIR = path.join(__dirname, "..", "assets", "email");
const APP_URL = "https://gudgide.web.app";
const SUPPORT_EMAIL = "support@gudgide.com";
const SITE_URL = "https://gudgide.com";
const REPORTING_EMAIL = "team@gudgide.com";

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
  hero: "gudgide-bots-hero@cid",
  heroSecurity: "gudgide-warriors-hero@cid",
  heroDeletion: "gudgide-panic-office-hero@cid",
  heroRenew: "gudgide-renew-journey-hero@cid",
  copy: "gudgide-copy-icon@cid",
};

/**
 * Security mail (reset, email change, confirmation codes) swaps the cube bots
 * for guardian shapes so members can tell account-protection mail apart at a
 * glance. Account-deletion mail has its own looping GIF of the shapes
 * panicking in an office; Plus-expiry renew mail uses a warm continue-the-path
 * GIF. GIF first frames are the still, so clients that do not animate
 * (Outlook desktop) show the same picture.
 */
const HERO_VARIANTS = {
  default: {
    cid: CID.hero,
    filename: "gudgide-email-bots-hero.jpg",
    contentType: "image/jpeg",
    alt: "gudgide guide bots celebrating Nigerian cultural diversity on the journey",
  },
  security: {
    cid: CID.heroSecurity,
    filename: "gudgide-email-warriors-hero.jpg",
    contentType: "image/jpeg",
    alt: "gudgide guardian shapes dressed as African warriors with shields and spears, protecting your account",
  },
  deletion: {
    cid: CID.heroDeletion,
    filename: "gudgide-email-panic-office-hero.gif",
    contentType: "image/gif",
    alt: "Red alert: gudgide shapes in Nigerian traditional hats panicking and running around an office with papers flying under a warning sign",
  },
  renew: {
    cid: CID.heroRenew,
    filename: "gudgide-email-renew-journey-hero.gif",
    contentType: "image/gif",
    alt: "gudgide shapes in Nigerian traditional hats packing a suitcase and pointing toward a golden path of stepping stones through an open doorway at sunrise — finish what you started",
  },
};

function heroVariantFor(name) {
  return HERO_VARIANTS[name] || HERO_VARIANTS.default;
}

function escapeHtml(value) {
  return String(value || "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;");
}

function emailAttachments({ includeCopyIcon = false, heroVariant } = {}) {
  const hero = heroVariantFor(heroVariant);
  const files = [
    { filename: "gudgide_logo.png", cid: CID.logo, contentType: "image/png" },
    { filename: hero.filename, cid: hero.cid, contentType: hero.contentType },
  ];
  if (includeCopyIcon) {
    files.push({
      filename: "gudgide-email-copy-icon.png",
      cid: CID.copy,
      contentType: "image/png",
    });
  }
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
 *   subject: string,
 *   preheader?: string,
 *   headline: string,
 *   lead: string,
 *   metaLine?: string,
 *   highlightTitle?: string,
 *   highlightHtml?: string,
 *   highlightHint?: string,
 *   sectionsHtml?: string,
 *   ctaLabel?: string,
 *   ctaUrl?: string,
 *   ctaHint?: string,
 *   footerNote?: string,
 *   text: string,
 *   includeCopyIcon?: boolean,
 *   heroVariant?: "default" | "security" | "deletion" | "renew",
 * }} opts
 */
function buildBrandedShell(opts) {
  const hero = heroVariantFor(opts.heroVariant);
  const subject = opts.subject;
  const preheader = opts.preheader || opts.lead;
  const ctaLabel = opts.ctaLabel || "Open gudgide";
  const ctaUrl = opts.ctaUrl || APP_URL;
  const footerNote =
    opts.footerNote ||
    "AI and community powered support for the diaspora.<br>You're protected by UK law and our policies.";

  const highlightBlock = opts.highlightHtml
    ? `<tr>
            <td style="padding:20px 28px 8px 28px;">
              <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="background:${GOLD.primary};border-radius:18px;">
                <tr>
                  <td class="gg-hl" style="padding:22px 20px;text-align:center;">
                    ${
                      opts.highlightTitle
                        ? `<p style="margin:0;font-family:Arial,Helvetica,sans-serif;font-size:12px;letter-spacing:0.16em;text-transform:uppercase;color:${GOLD.creamDeep};font-weight:700;">${escapeHtml(opts.highlightTitle)}</p>`
                        : ""
                    }
                    <div style="margin:${opts.highlightTitle ? "14px" : "0"} 0 0 0;color:#ffffff;">
                      ${opts.highlightHtml}
                    </div>
                    ${
                      opts.highlightHint
                        ? `<p style="margin:14px 0 0 0;font-family:Arial,Helvetica,sans-serif;font-size:13px;color:${GOLD.creamDeep};">${escapeHtml(opts.highlightHint)}</p>`
                        : ""
                    }
                  </td>
                </tr>
              </table>
            </td>
          </tr>`
    : "";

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
  <div style="display:none;max-height:0;overflow:hidden;opacity:0;">${escapeHtml(preheader)}</div>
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
              <img src="cid:${hero.cid}" width="560" alt="${escapeHtml(hero.alt)}" style="display:block;width:100%;max-width:560px;height:auto;border:0;border-radius:16px;">
            </td>
          </tr>
          <tr>
            <td style="padding:28px 28px 8px 28px;text-align:center;">
              <h1 style="margin:0;font-size:36px;line-height:1.15;letter-spacing:-0.03em;color:${GOLD.ink};font-weight:700;">
                ${escapeHtml(opts.headline)}
              </h1>
              <p style="margin:16px 0 0 0;font-family:Arial,Helvetica,sans-serif;font-size:17px;line-height:1.45;color:${GOLD.muted};">
                ${escapeHtml(opts.lead)}
              </p>
              ${
                opts.metaLine
                  ? `<p style="margin:10px 0 0 0;font-family:Arial,Helvetica,sans-serif;font-size:13px;color:#807667;">${escapeHtml(opts.metaLine)}</p>`
                  : ""
              }
            </td>
          </tr>
          ${highlightBlock}
          ${opts.sectionsHtml || ""}
          <tr>
            <td style="padding:20px 28px 28px 28px;text-align:center;">
              <a href="${escapeHtml(ctaUrl)}" style="display:inline-block;background:${GOLD.primary};color:#ffffff;font-family:Arial,Helvetica,sans-serif;font-size:16px;font-weight:700;text-decoration:none;padding:14px 28px;border-radius:999px;">
                ${escapeHtml(ctaLabel)}
              </a>
              ${
                opts.ctaHint
                  ? `<p style="margin:16px 0 0 0;font-family:Arial,Helvetica,sans-serif;font-size:13px;color:#807667;">${escapeHtml(opts.ctaHint)}</p>`
                  : ""
              }
            </td>
          </tr>
          <tr>
            <td class="gg-ft" style="padding:24px 28px;background:${GOLD.ink};text-align:center;">
              <p style="margin:0;font-family:Arial,Helvetica,sans-serif;font-size:14px;font-weight:700;color:#ffffff;">gudgide</p>
              <p style="margin:10px 0 0 0;font-family:Arial,Helvetica,sans-serif;font-size:12px;line-height:1.55;color:${GOLD.softText};">
                ${footerNote}
              </p>
              <p style="margin:14px 0 0 0;font-family:Arial,Helvetica,sans-serif;font-size:12px;line-height:1.7;color:#ffffff;">
                <a href="${APP_URL}" style="color:#ffffff;text-decoration:underline;"><span style="color:#ffffff;text-decoration:underline;">App</span></a>
                &nbsp;·&nbsp;
                <a href="${SITE_URL}" style="color:#ffffff;text-decoration:underline;"><span style="color:#ffffff;text-decoration:underline;">gudgide.com</span></a>
                &nbsp;·&nbsp;
                <a href="mailto:${SUPPORT_EMAIL}" style="color:#ffffff;text-decoration:underline;"><span style="color:#ffffff;text-decoration:underline;">${SUPPORT_EMAIL}</span></a>
                &nbsp;·&nbsp;
                <a href="mailto:${REPORTING_EMAIL}" style="color:#ffffff;text-decoration:underline;"><span style="color:#ffffff;text-decoration:underline;">${REPORTING_EMAIL}</span></a>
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
    text: opts.text,
    html,
    attachments: emailAttachments({
      includeCopyIcon: Boolean(opts.includeCopyIcon),
      heroVariant: opts.heroVariant,
    }),
  };
}

function marketingTrioHtml() {
  return `<tr>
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
          </tr>`;
}

/**
 * User welcome after email verified (signup complete for account).
 */
function buildSignupWelcomeEmail(opts) {
  const name = String(opts.firstName || "").trim();
  const headline = name ? `You're in, ${name}` : "You're in — welcome";
  const email = String(opts.email || "").trim().toLowerCase();
  const pathway = String(opts.pathwayLabel || "Diaspora");
  const subject = "Welcome to gudgide — your account is confirmed";
  const text = [
    headline,
    "",
    "Your email is confirmed. Your diaspora journey crew is ready.",
    email ? `Account: ${email}` : "",
    `Pathway: ${pathway}`,
    "",
    `Open the app: ${APP_URL}`,
    `Need help? ${SUPPORT_EMAIL}`,
  ]
    .filter(Boolean)
    .join("\n");

  return buildBrandedShell({
    subject,
    headline,
    lead: "Your email is confirmed. Explore Journey, Discover, and chat with community and experts anytime.",
    metaLine: email
      ? `Account ${email} · ${pathway} pathway`
      : `${pathway} pathway`,
    highlightTitle: "Account status",
    highlightHtml: `<p style="margin:0;font-family:Arial,Helvetica,sans-serif;font-size:28px;font-weight:700;color:#ffffff;">Email confirmed</p>`,
    highlightHint: "Finish identity on Profile to unlock community chat.",
    sectionsHtml: marketingTrioHtml(),
    ctaHint: "Start exploring gudgide in the app.",
    text,
  });
}

function opsDetailBlock(lines) {
  return lines.filter(Boolean).join("\n");
}

/**
 * Ops report when a confirmation OTP is emailed (never includes the code).
 */
function buildOtpOpsReportEmail(opts) {
  const email = String(opts.email || "").trim().toLowerCase();
  const uid = String(opts.uid || "");
  const pathway = String(opts.pathway || "other");
  const corridor = String(opts.corridor || "");
  const firstName = String(opts.firstName || "").trim();
  const subject = `[otp-sent] ${email || uid || "user"}`;
  const detail = opsDetailBlock([
    `event: confirmation_email_sent`,
    `uid: ${uid || "—"}`,
    `email: ${email || "—"}`,
    firstName ? `name: ${firstName}` : null,
    `pathway: ${pathway}`,
    corridor ? `corridor: ${corridor}` : null,
    `at: ${new Date().toISOString()}`,
  ]);
  const text = `gudgide ops report — confirmation email sent\n\n${detail}\n\n(Confirmation code omitted for security.)`;

  return buildBrandedShell({
    subject,
    headline: "Confirmation email sent",
    lead: "A registrant was sent a confirmation number. Review the account details below — the code itself is not included.",
    metaLine: "Ops report · team@gudgide.com",
    highlightTitle: "Registrant details",
    highlightHtml: `<p style="margin:0;font-family:Arial,Helvetica,sans-serif;font-size:15px;line-height:1.6;color:#ffffff;text-align:left;white-space:pre-line;">${escapeHtml(detail)}</p>`,
    ctaLabel: "Open Firebase console",
    ctaUrl: "https://console.firebase.google.com/project/gudgide/overview",
    text,
  });
}

/**
 * Ops-facing signup report after email verified (To team only — not a customer replica).
 */
function buildSignupOpsReportEmail(opts) {
  const email = String(opts.email || "").trim().toLowerCase();
  const uid = String(opts.uid || "");
  const pathway = String(opts.pathway || "other");
  const corridor = String(opts.corridor || "");
  const firstName = String(opts.firstName || "").trim();
  const subject = `[signup] ${email || uid || "new user"}`;
  const detail = opsDetailBlock([
    `event: signup_email_verified`,
    `uid: ${uid || "—"}`,
    `email: ${email || "—"}`,
    firstName ? `name: ${firstName}` : null,
    `pathway: ${pathway}`,
    corridor ? `corridor: ${corridor}` : null,
    `at: ${new Date().toISOString()}`,
  ]);
  const text = `New gudgide signup confirmed\n\n${detail}`;

  return buildBrandedShell({
    subject,
    headline: "New signup confirmed",
    lead: "A registrant verified their email. Account details for ops follow — this is not a copy of the customer welcome email.",
    metaLine: "Ops report · team@gudgide.com",
    highlightTitle: "Signup details",
    highlightHtml: `<p style="margin:0;font-family:Arial,Helvetica,sans-serif;font-size:15px;line-height:1.6;color:#ffffff;text-align:left;white-space:pre-line;">${escapeHtml(detail)}</p>`,
    ctaLabel: "Open ops console",
    ctaUrl: "https://console.firebase.google.com/project/gudgide/overview",
    text,
  });
}

/**
 * Ops payment report (To team only).
 */
function buildPaymentOpsReportEmail(opts) {
  const email = String(opts.email || "").trim().toLowerCase();
  const uid = String(opts.uid || "");
  const product = String(opts.product || "payment");
  const status = String(opts.status || "recorded");
  const gateway = String(opts.gateway || "");
  const currency = String(opts.currency || "").toUpperCase();
  const amountMinor = Number(opts.amountMinor || 0);
  const displayAmount =
    currency && Number.isFinite(amountMinor) && amountMinor > 0
      ? `${currency} ${(amountMinor / 100).toLocaleString("en-GB", {
          minimumFractionDigits: currency === "NGN" ? 0 : 2,
          maximumFractionDigits: 2,
        })}`
      : "—";
  const subject = `[payment] ${product} · ${status} · ${email || uid || "user"}`;
  const detail = opsDetailBlock([
    `event: payment_${status}`,
    `uid: ${uid || "—"}`,
    `email: ${email || "—"}`,
    `product: ${product}`,
    `amount: ${displayAmount}`,
    gateway ? `gateway: ${gateway}` : null,
    `at: ${new Date().toISOString()}`,
  ]);
  const text = `gudgide ops report — payment\n\n${detail}`;

  return buildBrandedShell({
    subject,
    headline: "Payment activity report",
    lead: "A payment event was recorded. Ops summary below — not a replica of the customer receipt.",
    metaLine: "Ops report · team@gudgide.com",
    highlightTitle: "Payment details",
    highlightHtml: `<p style="margin:0;font-family:Arial,Helvetica,sans-serif;font-size:15px;line-height:1.6;color:#ffffff;text-align:left;white-space:pre-line;">${escapeHtml(detail)}</p>`,
    ctaLabel: "Open Firebase console",
    ctaUrl: "https://console.firebase.google.com/project/gudgide/firestore",
    text,
  });
}

/**
 * Payment receipt / notice for user (Plus, advisor, etc.).
 */
function buildPaymentEmail(opts) {
  const product = String(opts.product || "payment");
  const status = String(opts.status || "recorded");
  const gateway = String(opts.gateway || "");
  const currency = String(opts.currency || "").toUpperCase();
  const amountMinor = Number(opts.amountMinor || 0);
  // Why: Checkout intents use minor units (pence/kobo).
  const displayAmount =
    currency && Number.isFinite(amountMinor) && amountMinor > 0
      ? `${currency} ${(amountMinor / 100).toLocaleString("en-GB", {
          minimumFractionDigits: currency === "NGN" ? 0 : 2,
          maximumFractionDigits: 2,
        })}`
      : String(opts.amountLabel || product);

  const subject = `gudgide payment · ${product} · ${status}`;
  const text = [
    `Payment ${status}`,
    `Product: ${product}`,
    `Amount: ${displayAmount}`,
    gateway ? `Gateway: ${gateway}` : "",
    opts.email ? `Account: ${opts.email}` : "",
    "",
    `Open the app: ${APP_URL}`,
  ]
    .filter(Boolean)
    .join("\n");

  return buildBrandedShell({
    subject,
    headline: status === "failed" ? "Payment needs attention" : "Payment recorded",
    lead:
      status === "failed"
        ? "We could not complete this charge. No worry — try again in Plan, or contact support."
        : "Thanks — your payment activity on gudgide is recorded below.",
    metaLine: [opts.email, gateway].filter(Boolean).join(" · "),
    highlightTitle: product.replace(/_/g, " "),
    highlightHtml: `<p style="margin:0;font-family:Arial,Helvetica,sans-serif;font-size:32px;font-weight:700;color:#ffffff;">${escapeHtml(displayAmount)}</p>
      <p style="margin:10px 0 0 0;font-family:Arial,Helvetica,sans-serif;font-size:14px;color:${GOLD.creamDeep};">Status: ${escapeHtml(status)}</p>`,
    sectionsHtml: marketingTrioHtml(),
    ctaHint: "Manage Plan anytime in Profile → Plan.",
    text,
  });
}

/**
 * Important alert (HITL escalation, moderation, security).
 * Corpus Tier 1 reviews use plain-English copy so staff can act without codes.
 */
function buildAlertEmail(opts) {
  const kind = String(opts.kind || "alert");
  const reason = String(opts.reason || "important_event");
  const uid = String(opts.uid || "");
  const snippet = String(opts.snippet || "").slice(0, 1500);
  const escalationId = String(opts.escalationId || "");
  const isCorpusReview = reason === "corpus_change_tier1";

  if (isCorpusReview) {
    const title = String(opts.title || "Official guidance").trim();
    const plainEnglish =
      String(opts.plainEnglish || "").trim() ||
      `An official guidance page we use for advice has changed: “${title}”. We have not updated the app yet.`;
    const changeSummary =
      String(opts.changeSummary || "").trim() ||
      "Open the official page and Admin → Knowledge reviews to compare.";
    const whatYouCanDo =
      String(opts.whatYouCanDo || "").trim() ||
      "In Admin → Knowledge reviews: Approve to use the new page, or Leave for now to keep the current approved version.";
    const sourceUrl = String(opts.sourceUrl || "").trim();
    const documentId = String(opts.documentId || "").trim();
    const subject = `Guidance page changed — please review${title ? `: ${title}` : ""}`;
    const bodyLines = [
      plainEnglish,
      "",
      `What changed: ${changeSummary}`,
      "",
      whatYouCanDo,
      sourceUrl ? `Source: ${sourceUrl}` : null,
      documentId ? `Document: ${documentId}` : null,
      escalationId ? `Ticket: ${escalationId}` : null,
      `at: ${new Date().toISOString()}`,
    ].filter(Boolean);
    const text = `gudgide knowledge review\n\n${bodyLines.join("\n")}`;
    const highlightHtml = `<p style="margin:0;font-family:Arial,Helvetica,sans-serif;font-size:15px;line-height:1.6;color:#ffffff;text-align:left;">${escapeHtml(plainEnglish)}</p>
      <p style="margin:14px 0 0 0;font-family:Arial,Helvetica,sans-serif;font-size:14px;line-height:1.55;color:${GOLD.creamDeep};text-align:left;"><strong style="color:#ffffff;">What changed</strong><br/>${escapeHtml(changeSummary)}</p>
      <p style="margin:14px 0 0 0;font-family:Arial,Helvetica,sans-serif;font-size:14px;line-height:1.55;color:${GOLD.creamDeep};text-align:left;"><strong style="color:#ffffff;">What you can do</strong><br/>${escapeHtml(whatYouCanDo)}</p>`;

    return buildBrandedShell({
      subject,
      headline: "Guidance page changed",
      lead: "Please review this official source before we update advice in the app.",
      metaLine: title,
      highlightTitle: "Review summary",
      highlightHtml,
      ctaLabel: "Open Admin dashboard",
      ctaUrl: opts.ctaUrl || APP_URL,
      text,
    });
  }

  const subject = `[alert:${kind}] ${reason}${escalationId ? ` · ${escalationId}` : ""}`;
  const detail = [
    `kind: ${kind}`,
    `reason: ${reason}`,
    uid ? `uid: ${uid}` : null,
    escalationId ? `escalationId: ${escalationId}` : null,
    snippet ? `snippet: ${snippet}` : null,
    `at: ${new Date().toISOString()}`,
  ]
    .filter(Boolean)
    .join("\n");
  const text = `gudgide important alert\n\n${detail}`;

  return buildBrandedShell({
    subject,
    headline: "Important alert",
    lead: "A high-priority event needs team attention on gudgide.",
    metaLine: `${kind} · ${reason}`,
    highlightTitle: "Alert details",
    highlightHtml: `<p style="margin:0;font-family:Arial,Helvetica,sans-serif;font-size:15px;line-height:1.6;color:#ffffff;text-align:left;white-space:pre-line;">${escapeHtml(detail)}</p>`,
    ctaLabel: "Open Admin dashboard",
    ctaUrl: opts.ctaUrl || APP_URL,
    text,
  });
}

function formatUtcDateTime(date) {
  const day = date.toLocaleDateString("en-GB", {
    day: "numeric",
    month: "long",
    year: "numeric",
    timeZone: "UTC",
  });
  const time = date.toLocaleTimeString("en-GB", {
    hour: "2-digit",
    minute: "2-digit",
    hour12: false,
    timeZone: "UTC",
  });
  return `${day}, ${time} UTC`;
}

/** Person block for staff mail. Blank fields read "Not on file", never blank. */
function memberReportPersonRows(person) {
  return [
    ["Full name", person.fullName || "Not on file"],
    ["Name shown in chat", person.chatName || "Not set"],
    ["Email", person.email || "Not on file"],
    ["User ID", person.uid || "Not on file"],
  ];
}

function memberReportDetailSectionHtml(title, rows) {
  const rowsHtml = rows
    .map(
      ([label, value]) => `<tr>
                  <td style="padding:5px 12px 5px 0;width:40%;vertical-align:top;font-family:Arial,Helvetica,sans-serif;font-size:14px;color:${GOLD.muted};">${escapeHtml(label)}</td>
                  <td style="padding:5px 0;vertical-align:top;font-family:Arial,Helvetica,sans-serif;font-size:14px;color:${GOLD.ink};word-break:break-word;">${escapeHtml(value)}</td>
                </tr>`
    )
    .join("");
  return `<tr>
            <td style="padding:18px 28px 0 28px;">
              <p style="margin:0 0 6px 0;font-family:Arial,Helvetica,sans-serif;font-size:13px;letter-spacing:0.12em;text-transform:uppercase;color:${GOLD.primary};font-weight:700;">${escapeHtml(title)}</p>
              <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0">${rowsHtml}</table>
            </td>
          </tr>`;
}

/**
 * Staff email for a member report on a chat message.
 * Why: the team acts on these emails, so they name the people, quote the
 * message, and state the reason in plain English. Raw ids are kept only as a
 * reference line at the bottom.
 *
 * @param {{
 *   severe: boolean,
 *   ruleLabel: string,
 *   roomLabel: string,
 *   reporter: {uid: string, fullName: string, chatName: string, email: string},
 *   reported: {uid: string, fullName: string, chatName: string, email: string},
 *   messageText: string,
 *   note: string,
 *   ticketId: string,
 *   reportedAt: Date,
 * }} opts
 */
function buildMemberReportEmail(opts) {
  const severe = opts.severe === true;
  const ruleLabel = String(opts.ruleLabel || "Reported message").trim();
  const roomLabel = String(opts.roomLabel || "Unknown room").trim();
  const reporter = opts.reporter;
  const reported = opts.reported;
  const messageText = String(opts.messageText || "").slice(0, 1500).trim();
  const note = String(opts.note || "").trim();
  const ticketId = String(opts.ticketId || "").trim();
  const reportedAt = formatUtcDateTime(opts.reportedAt);
  const headline = severe ? "Urgent member report" : "Member report";
  const subject = `${headline}: ${ruleLabel} · message by ${reported.chatName}`;
  const lead = `${reporter.chatName} reported a message from ${reported.chatName} in ${roomLabel}.`;
  const hiddenLine = severe
    ? "Message hidden for everyone: Yes"
    : "Message hidden for everyone: No";
  const messageBody = messageText || "(no text)";
  const noteBody = note || "No note added.";

  const text = [
    headline,
    "",
    lead,
    "",
    `Reason: ${ruleLabel}`,
    hiddenLine,
    `Reported at: ${reportedAt}`,
    "",
    "Reported by",
    ...memberReportPersonRows(reporter).map(([label, value]) => `  ${label}: ${value}`),
    "",
    "Reported member (wrote the message)",
    ...memberReportPersonRows(reported).map(([label, value]) => `  ${label}: ${value}`),
    "",
    "Message reported",
    `"${messageBody}"`,
    "",
    `Reporter's note: ${noteBody}`,
    "",
    ticketId ? `Reference: ${ticketId}` : null,
  ]
    .filter((line) => line !== null)
    .join("\n");

  const sectionsHtml = [
    memberReportDetailSectionHtml("Reported by", memberReportPersonRows(reporter)),
    memberReportDetailSectionHtml(
      "Reported member (wrote the message)",
      memberReportPersonRows(reported)
    ),
    `<tr>
            <td style="padding:18px 28px 0 28px;">
              <p style="margin:0 0 6px 0;font-family:Arial,Helvetica,sans-serif;font-size:13px;letter-spacing:0.12em;text-transform:uppercase;color:${GOLD.primary};font-weight:700;">Message reported</p>
              <p style="margin:0;padding:12px 14px;border-radius:12px;background:${GOLD.cream};font-family:Arial,Helvetica,sans-serif;font-size:15px;line-height:1.5;color:${GOLD.ink};white-space:pre-wrap;word-break:break-word;">${escapeHtml(messageBody)}</p>
            </td>
          </tr>`,
    memberReportDetailSectionHtml("Reporter's note", [["Note", noteBody]]),
    ticketId
      ? memberReportDetailSectionHtml("Reference", [["Ticket", ticketId]])
      : "",
  ].join("");

  return buildBrandedShell({
    subject,
    headline,
    lead,
    metaLine: `${ruleLabel} · ${reportedAt}`,
    highlightTitle: "Reason",
    highlightHtml: `<p style="margin:0;font-family:Arial,Helvetica,sans-serif;font-size:20px;line-height:1.35;font-weight:700;color:#ffffff;">${escapeHtml(ruleLabel)}</p>`,
    highlightHint: severe
      ? "This message is hidden for everyone. Review it urgently."
      : undefined,
    sectionsHtml,
    ctaLabel: "Open Admin dashboard",
    ctaUrl: APP_URL,
    text,
  });
}

/**
 * Ops report for in-app feedback / email-operators (To team only).
 * Why: CS needs the message plus full contact/profile context, not a blank mailto.
 */
function buildFeedbackOpsReportEmail(opts) {
  const kind = String(opts.kind || "feedback");
  const menu = String(opts.menu || "App");
  const note = String(opts.note || "").slice(0, 4000);
  const feedbackId = String(opts.feedbackId || "");
  const screenshots = Array.isArray(opts.screenshots)
    ? opts.screenshots.map(String).filter(Boolean)
    : [];
  const user = opts.user && typeof opts.user === "object" ? opts.user : {};
  const email = String(user.email || opts.email || "")
    .trim()
    .toLowerCase();
  const name = String(user.fullLegalName || opts.fullLegalName || "").trim();
  const uid = String(user.uid || opts.uid || "");
  const categoryLabel = String(opts.categoryLabel || opts.category || "General").trim();
  const subject = `[${kind}] ${categoryLabel} · ${menu} · ${email || name || uid || "user"}`;
  const detail = opsDetailBlock([
    `event: ${kind}`,
    `category: ${categoryLabel}`,
    `feedbackId: ${feedbackId || "—"}`,
    `menu: ${menu}`,
    `uid: ${uid || "—"}`,
    `name: ${name || "—"}`,
    `email: ${email || "—"}`,
    user.phone ? `phone: ${user.phone}` : null,
    user.phoneUk ? `phoneUk: ${user.phoneUk}` : null,
    user.phoneNg ? `phoneNg: ${user.phoneNg}` : null,
    user.fullAddress ? `address: ${user.fullAddress}` : null,
    user.ukFullAddress ? `ukAddress: ${user.ukFullAddress}` : null,
    user.ngFullAddress ? `ngAddress: ${user.ngFullAddress}` : null,
    user.corridor ? `corridor: ${user.corridor}` : null,
    user.pathway ? `pathway: ${user.pathway}` : null,
    user.readinessStage ? `readiness: ${user.readinessStage}` : null,
    user.identityLevel != null && user.identityLevel !== ""
      ? `identityLevel: ${user.identityLevel}`
      : null,
    user.planTier ? `planTier: ${user.planTier}` : null,
    user.ukIdType ? `ukIdType: ${user.ukIdType}` : null,
    user.ukIdNumber ? `ukIdNumber: ${user.ukIdNumber}` : null,
    user.nin ? `nin: ${user.nin}` : null,
    user.passportNumber ? `passportNumber: ${user.passportNumber}` : null,
    `at: ${new Date().toISOString()}`,
    "",
    "message:",
    note || "(empty)",
    ...(screenshots.length
      ? ["", "screenshots:", ...screenshots.map((url, i) => `${i + 1}. ${url}`)]
      : []),
  ]);
  const text = `gudgide ops report — ${kind}\n\n${detail}`;

  return buildBrandedShell({
    subject,
    headline: kind === "email_operators" ? "Email operators" : "New feedback",
    lead:
      kind === "email_operators"
        ? "A user messaged operators from Help & Support. Full details and message below — also on the staff dashboard."
        : "A user submitted in-app feedback. Full details and message below — also on the staff dashboard.",
    metaLine: "Ops report · team@gudgide.com",
    highlightTitle: `${menu} · ${kind.replace(/_/g, " ")}`,
    highlightHtml: `<p style="margin:0;font-family:Arial,Helvetica,sans-serif;font-size:15px;line-height:1.6;color:#ffffff;text-align:left;white-space:pre-line;">${escapeHtml(detail)}</p>`,
    ctaLabel: "Open feedback inbox",
    ctaUrl: "https://console.firebase.google.com/project/gudgide/firestore/data/~2Ffeedback",
    text,
  });
}

/**
 * What the member is told about our follow-up. Why: the team follows up by
 * phone unless the member chose email, and the number is never printed in full
 * (mail can be forwarded) — only its last three digits.
 */
function deletionFollowUpLine({ contactPreference, phone, email }) {
  const tail = phoneTail(phone);
  if (contactPreference === "phone" && tail) {
    return `A member of the gudgide team will call you on the number ending ${tail} to hear how we could have done better, and to help if we can. If now is not a good time, email ${SUPPORT_EMAIL} and tell us when suits you.`;
  }
  return `A member of the gudgide team will email you${email ? ` at ${email}` : ""} rather than call, to hear how we could have done better and to help if we can.`;
}

/**
 * Cooling-off notice after the user schedules account deletion (30-day grace).
 * Goes to the member only — the team gets {@link buildAccountDeletionOpsReportEmail}.
 */
function buildAccountDeletionCoolingOffEmail(opts) {
  const email = String(opts.email || "").trim().toLowerCase();
  const dueLabel = String(opts.dueLabel || "in 30 days").trim();
  const requestId = String(opts.requestId || "").trim();
  const followUp = deletionFollowUpLine({
    contactPreference: opts.contactPreference,
    phone: opts.phone,
    email,
  });
  const subject = "Your gudgide account will be deleted in 30 days";
  const text = [
    "Account deletion scheduled",
    "",
    `Your account will be permanently deleted ${dueLabel}.`,
    "Log back in at any time before then to cancel this request.",
    "",
    followUp,
    "",
    "When deletion completes: personal information, uploaded documents, and login details are erased. Past group chat messages and timeline milestones stay visible but are permanently anonymized and detached from your identity.",
    requestId ? `Request ID: ${requestId}` : "",
    email ? `Account: ${email}` : "",
    "",
    `Open the app: ${APP_URL}`,
    `Need help? ${SUPPORT_EMAIL}`,
  ]
    .filter(Boolean)
    .join("\n");

  return buildBrandedShell({
    subject,
    headline: "Deletion scheduled",
    lead: `Your account will be permanently deleted ${dueLabel}. Log back in before then to cancel.`,
    metaLine: email
      ? `Account ${email}${requestId ? ` · Request ${requestId}` : ""}`
      : requestId
        ? `Request ${requestId}`
        : "Account deletion",
    highlightTitle: "Grace period",
    highlightHtml: `<p style="margin:0;font-family:Arial,Helvetica,sans-serif;font-size:22px;font-weight:700;color:#ffffff;">30 days to cancel</p>`,
    highlightHint: "Signing in again cancels the deletion request automatically.",
    sectionsHtml: `<tr>
            <td style="padding:8px 28px 8px 28px;">
              <p style="margin:0;font-family:Arial,Helvetica,sans-serif;font-size:15px;line-height:1.55;color:${GOLD.ink};">
                <strong>What happens next.</strong> ${escapeHtml(followUp)}
              </p>
              <p style="margin:14px 0 0 0;font-family:Arial,Helvetica,sans-serif;font-size:15px;line-height:1.55;color:${GOLD.ink};">
                When the grace period ends, your personal information, uploaded documents, and login details are permanently erased. Community chat messages and journey timeline milestones remain as anonymized statistical data so conversations and AI guidance stay coherent.
              </p>
            </td>
          </tr>`,
    ctaLabel: "Open gudgide to cancel",
    ctaUrl: APP_URL,
    ctaHint: "Log in before the due date to keep your account.",
    heroVariant: "deletion",
    text,
  });
}

/**
 * Priority report for the team when a member schedules account deletion.
 * Why: the team calls (or emails) the member before the grace period ends, so
 * this carries the exit-survey answer and exactly how to reach them. The member
 * gets {@link buildAccountDeletionCoolingOffEmail} separately.
 */
function buildAccountDeletionOpsReportEmail(opts) {
  const requestId = String(opts.requestId || "").trim();
  const uid = String(opts.uid || "").trim();
  const name = String(opts.fullLegalName || "").trim();
  const email = String(opts.email || "").trim().toLowerCase();
  const phone = String(opts.phone || "").trim();
  const prefersPhone = opts.contactPreference === "phone" && Boolean(phone);
  const reasonLabel = String(opts.reasonLabel || "Not given").trim();
  const reasonDetail = String(opts.reasonDetail || "").trim();
  const dueLabel = String(opts.dueLabel || "in 30 days").trim();
  const hasComplaint = opts.hasComplaint === true;
  const who = email || name || uid || "member";
  const contactAction = prefersPhone
    ? `CALL ${phone}`
    : `EMAIL ${email || "(no email on file)"} — member prefers email`;
  const priorityTag = hasComplaint ? "COMPLAINT" : "NORMAL";

  const subject = `[PRIORITY · ${priorityTag}] Account deletion · ${who}`;
  const detail = opsDetailBlock([
    `request: ${requestId || "—"}`,
    `uid: ${uid || "—"}`,
    `name: ${name || "—"}`,
    `email: ${email || "—"}`,
    `phone: ${phone || "— (none given)"}`,
    `contact: ${contactAction}`,
    `plan: ${String(opts.planTier || "free")}`,
    `priority: ${hasComplaint ? "complaint (red)" : "normal (orange)"}`,
    `deleted ${dueLabel}`,
    "",
    `reason: ${reasonLabel}`,
    reasonDetail ? `in their words: ${reasonDetail}` : null,
    `at: ${new Date().toISOString()}`,
  ]);
  const text = `gudgide ops report — account deletion (PRIORITY · ${priorityTag})\n\n${detail}\n\nOpen Admin → Dashboard → Deletions.`;

  return buildBrandedShell({
    subject,
    preheader: `Priority (${priorityTag}): ${who} scheduled account deletion. ${contactAction}.`,
    headline: hasComplaint ? "Complaint deletion" : "Deletion request",
    lead: hasComplaint
      ? `A member scheduled account deletion with a complaint. Reach out before it completes ${dueLabel}.`
      : `A member scheduled a normal account deletion. Reach out before it completes ${dueLabel}.`,
    metaLine: "Priority ops report · team@gudgide.com",
    highlightTitle: prefersPhone ? "Call this member" : "Email this member",
    highlightHtml: `<p style="margin:0;font-family:Arial,Helvetica,sans-serif;font-size:22px;font-weight:700;color:#ffffff;word-break:break-all;">${escapeHtml(prefersPhone ? phone : email || "No email on file")}</p>`,
    highlightHint: `Reason: ${reasonLabel}${hasComplaint ? " · Complaint" : ""}`,
    sectionsHtml: `<tr>
            <td style="padding:8px 28px 8px 28px;">
              <p style="margin:0;font-family:Arial,Helvetica,sans-serif;font-size:14px;line-height:1.6;color:${GOLD.ink};text-align:left;white-space:pre-line;">${escapeHtml(detail)}</p>
            </td>
          </tr>`,
    ctaLabel: "Open admin dashboard",
    ctaUrl: APP_URL,
    heroVariant: "deletion",
    text,
  });
}

/** Why: shared by reset + email-change so both read as the same safety family. */
function securityNoteSection(paragraph, fallbackUrl) {
  return `<tr>
            <td style="padding:8px 28px 8px 28px;">
              <p style="margin:0;font-family:Arial,Helvetica,sans-serif;font-size:15px;line-height:1.55;color:${GOLD.ink};">
                ${escapeHtml(paragraph)}
              </p>
              <p style="margin:14px 0 0 0;font-family:Arial,Helvetica,sans-serif;font-size:12px;line-height:1.5;color:#807667;word-break:break-all;">
                Button not working? Paste this link into your browser:<br>
                <a href="${escapeHtml(fallbackUrl)}" style="color:${GOLD.primary};">${escapeHtml(fallbackUrl)}</a>
              </p>
            </td>
          </tr>`;
}

const SECURITY_FOOTER_NOTE =
  "Your guardians never ask for your password by email or chat.<br>If this wasn't you, ignore this email or contact support.";

/**
 * Password-reset link (customer only — the link is a credential, never BCC'd).
 * @param {{ email?: string, resetUrl: string, expiresMinutes?: number }} opts
 */
function buildPasswordResetEmail(opts) {
  const email = String(opts.email || "").trim().toLowerCase();
  const resetUrl = String(opts.resetUrl || "");
  const expiresMinutes = Number(opts.expiresMinutes || 60);
  const expiresLabel =
    expiresMinutes % 60 === 0
      ? `${expiresMinutes / 60} hour${expiresMinutes === 60 ? "" : "s"}`
      : `${expiresMinutes} minutes`;
  const subject = "Reset your gudgide password";
  const text = [
    "Reset your password",
    "",
    "We got a request to reset the password for your gudgide account.",
    email ? `Account: ${email}` : "",
    "",
    `Choose a new password (link works for ${expiresLabel}):`,
    resetUrl,
    "",
    "If you didn't ask for this, ignore this email — your password stays the same.",
    `Need help? ${SUPPORT_EMAIL}`,
  ]
    .filter((line) => line !== "")
    .join("\n");

  return buildBrandedShell({
    subject,
    preheader: `Choose a new gudgide password. The link works for ${expiresLabel}.`,
    headline: "Reset your password",
    lead: "We got a request to reset the password for your gudgide account. Tap the button to choose a new one.",
    metaLine: email ? `Account ${email}` : "Password reset",
    highlightTitle: "Link expires in",
    highlightHtml: `<p style="margin:0;font-family:Arial,Helvetica,sans-serif;font-size:28px;font-weight:700;color:#ffffff;">${escapeHtml(expiresLabel)}</p>`,
    highlightHint: "For your safety the link works once.",
    sectionsHtml: securityNoteSection(
      "If you didn't ask for this, you can safely ignore this email — your password will not change.",
      resetUrl
    ),
    ctaLabel: "Choose a new password",
    ctaUrl: resetUrl,
    footerNote: SECURITY_FOOTER_NOTE,
    heroVariant: "security",
    text,
  });
}

/**
 * Verify-and-change sign-in email link (sent to the NEW address).
 * @param {{ currentEmail?: string, newEmail: string, verifyUrl: string }} opts
 */
function buildEmailChangeEmail(opts) {
  const currentEmail = String(opts.currentEmail || "").trim().toLowerCase();
  const newEmail = String(opts.newEmail || "").trim().toLowerCase();
  const verifyUrl = String(opts.verifyUrl || "");
  const subject = "Confirm your new gudgide sign-in email";
  const text = [
    "Confirm your new sign-in email",
    "",
    currentEmail
      ? `Your gudgide sign-in email will change from ${currentEmail} to ${newEmail}.`
      : `Your gudgide sign-in email will change to ${newEmail}.`,
    "It only changes after you open this link:",
    verifyUrl,
    "",
    "If you didn't ask for this, ignore this email — nothing changes.",
    `Need help? ${SUPPORT_EMAIL}`,
  ].join("\n");

  return buildBrandedShell({
    subject,
    preheader: "Open the link to finish changing your gudgide sign-in email.",
    headline: "Confirm your new email",
    lead: "Open the link below to make this address your gudgide sign-in email. Until you do, nothing changes.",
    metaLine: currentEmail ? `${currentEmail} → ${newEmail}` : newEmail,
    highlightTitle: "New sign-in email",
    highlightHtml: `<p style="margin:0;font-family:Arial,Helvetica,sans-serif;font-size:20px;font-weight:700;color:#ffffff;word-break:break-all;">${escapeHtml(newEmail)}</p>`,
    highlightHint: "Your current sign-in email stays active until you confirm.",
    sectionsHtml: securityNoteSection(
      "If you didn't ask to change your email, ignore this message and consider changing your password.",
      verifyUrl
    ),
    ctaLabel: "Confirm new email",
    ctaUrl: verifyUrl,
    footerNote: SECURITY_FOOTER_NOTE,
    heroVariant: "security",
    text,
  });
}

/**
 * Destination country launch notice (members + waitlist).
 * Why: first marketing-style emitter — callers must honour emailNotificationsEnabled
 * for members; waitlist opt-in is itself consent to this launch mail.
 */
function buildCountryLaunchEmail(opts) {
  const email = String(opts.email || "").trim().toLowerCase();
  const country = String(opts.destinationCountry || "")
    .trim()
    .toUpperCase();
  const waitlist = Boolean(opts.waitlist);
  const customTitle = String(opts.title || "").trim();
  const customBody = String(opts.body || "").trim();
  const headline =
    customTitle ||
    (country ? `gudgide is live for ${country}` : "A new destination is live");
  const lead =
    customBody ||
    (country
      ? `Good news — we have launched our services for destination ${country}. Open gudgide to continue.`
      : "Good news — a destination you asked about is now live on gudgide.");
  const subject = country
    ? `gudgide has launched for ${country}`
    : "gudgide has launched a new destination";
  const text = [
    headline,
    "",
    lead,
    email ? `Account / notify email: ${email}` : "",
    waitlist
      ? "You asked us to email you when this destination launched. Create or open your account to continue."
      : "Open the app to see your Journey and Discover for this destination.",
    "",
    `Open the app: ${APP_URL}`,
    `Need help? ${SUPPORT_EMAIL}`,
  ]
    .filter(Boolean)
    .join("\n");

  return buildBrandedShell({
    subject,
    headline,
    lead,
    metaLine: email
      ? `${email}${country ? ` · ${country}` : ""}`
      : country || "Destination launch",
    highlightTitle: "Destination launch",
    highlightHtml: `<p style="margin:0;font-family:Arial,Helvetica,sans-serif;font-size:28px;font-weight:700;color:#ffffff;">${escapeHtml(country || "Live")}</p>`,
    highlightHint: waitlist
      ? "You opted in for this launch email."
      : "Also available in your in-app notification inbox.",
    sectionsHtml: `<tr>
            <td style="padding:8px 28px 8px 28px;">
              <p style="margin:0;font-family:Arial,Helvetica,sans-serif;font-size:15px;line-height:1.55;color:${GOLD.ink};">${escapeHtml(lead)}</p>
            </td>
          </tr>`,
    ctaLabel: "Open gudgide",
    ctaUrl: APP_URL,
    ctaHint: waitlist
      ? "Register or sign in to keep your account ready."
      : "Open Settings → Guide if you want to review your destination.",
    text,
  });
}

/** Heads-up 3 days before a prepaid Plus pass ends (planExpiry sweep). */
function buildPlanExpiryReminderEmail(opts) {
  const { planExpiringEmailCopy } = require("./planExpiryCopy");
  const email = String(opts.email || "").trim().toLowerCase();
  const copy = planExpiringEmailCopy({
    expiresLabel: opts.expiresLabel,
  });
  const text = [
    copy.text,
    email ? `Account: ${email}` : "",
    "",
    `Open the app: ${APP_URL}`,
    `Need help? ${SUPPORT_EMAIL}`,
  ]
    .filter(Boolean)
    .join("\n");

  return buildBrandedShell({
    subject: copy.subject,
    headline: copy.headline,
    lead: copy.lead,
    metaLine: email ? `Account ${email}` : "Plus",
    highlightTitle: copy.highlightTitle,
    highlightHtml: `<p style="margin:0;font-family:Arial,Helvetica,sans-serif;font-size:22px;font-weight:700;color:#ffffff;">3 days left</p>`,
    highlightHint: copy.highlightHint,
    sectionsHtml: `<tr>
            <td style="padding:8px 28px 8px 28px;">
              <p style="margin:0;font-family:Arial,Helvetica,sans-serif;font-size:15px;line-height:1.55;color:${GOLD.ink};">
                ${escapeHtml(copy.stays)}
              </p>
              <p style="margin:14px 0 0 0;font-family:Arial,Helvetica,sans-serif;font-size:15px;line-height:1.55;color:${GOLD.ink};">
                ${escapeHtml(copy.pauses)}
              </p>
              <p style="margin:14px 0 0 0;font-family:Arial,Helvetica,sans-serif;font-size:15px;line-height:1.55;color:${GOLD.ink};">
                ${escapeHtml(copy.softExit)}
              </p>
            </td>
          </tr>`,
    ctaLabel: copy.ctaLabel,
    ctaUrl: APP_URL,
    ctaHint: copy.ctaHint,
    heroVariant: "renew",
    text,
  });
}

/**
 * Partnership request sent by staff from the admin Partners panel.
 * `message` is the body staff previewed and may have edited; it is the only
 * free text, and is escaped here. Replies go to the team inbox via the button.
 */
function buildPartnershipRequestEmail(opts) {
  const partnerName = String(opts.partnerName || "your organisation").trim();
  const contactName = String(opts.contactName || "").trim();
  const senderName = String(opts.senderName || "The gudgide team").trim();
  const message = String(opts.message || "").trim();
  const greeting = contactName ? `Hello ${contactName},` : "Hello,";
  const subject = `Partnership with gudgide — ${partnerName}`;
  const text = [
    greeting,
    "",
    message,
    "",
    `Reply to this email or write to ${REPORTING_EMAIL}.`,
    "",
    senderName,
    "gudgide — AI and community support for the diaspora",
    SITE_URL,
  ].join("\n");

  const paragraphs = message
    .split(/\n{2,}/)
    .map(
      (p) =>
        `<p style="margin:0 0 14px 0;font-family:Arial,Helvetica,sans-serif;font-size:15px;line-height:1.6;color:${GOLD.ink};">${escapeHtml(p).replace(/\n/g, "<br/>")}</p>`
    )
    .join("");

  return buildBrandedShell({
    subject,
    headline: "Let's work together",
    lead: `An invitation to partner with gudgide, for ${partnerName}.`,
    sectionsHtml: `<tr>
            <td style="padding:8px 28px 8px 28px;">
              <p style="margin:0 0 14px 0;font-family:Arial,Helvetica,sans-serif;font-size:15px;line-height:1.6;color:${GOLD.ink};">${escapeHtml(greeting)}</p>
              ${paragraphs}
              <p style="margin:0;font-family:Arial,Helvetica,sans-serif;font-size:15px;line-height:1.6;color:${GOLD.ink};">${escapeHtml(senderName)}</p>
            </td>
          </tr>`,
    ctaLabel: "Reply to the team",
    ctaUrl: `mailto:${REPORTING_EMAIL}?subject=${encodeURIComponent(subject)}`,
    ctaHint: `Or write to ${REPORTING_EMAIL}.`,
    text,
  });
}

/**
 * One-time staff MFA backup codes (security hero). Never BCC — codes are credentials.
 * @param {{ email?: string, codes: string[] }} opts
 */
/**
 * Staff Admin invite — sign in with this email, then Settings → Staff / admin.
 * BCC team@ via sendMail default (ops copy of who was invited).
 * @param {{
 *   email: string,
 *   departmentLabel?: string,
 *   teamLabel?: string,
 *   packLabel?: string,
 *   expiresAt?: Date | null,
 * }} opts
 */
function buildStaffInviteEmail(opts) {
  const email = String(opts.email || "").trim().toLowerCase();
  const dept = String(opts.departmentLabel || "").trim();
  const team = String(opts.teamLabel || "").trim();
  const pack = String(opts.packLabel || "").trim();
  const expires = opts.expiresAt instanceof Date ? opts.expiresAt : null;
  const expiryLine = expires
    ? `This invite expires on ${expires.toISOString().slice(0, 10)}.`
    : "";
  const placement = [dept, team].filter(Boolean).join(" · ");
  const subject = "You're invited to gudgide Admin";
  const text = [
    "gudgide Admin invite",
    "",
    "You have been invited to the gudgide staff Admin console.",
    email ? `Sign in with: ${email}` : "",
    placement ? `Department: ${placement}` : "",
    pack
      ? `When you accept, the "${pack}" privilege pack will apply automatically.`
      : "A super admin will assign Admin privileges after you accept.",
    expiryLine,
    "",
    "Steps:",
    "1. Open the app and sign in with this email (verify if prompted).",
    "2. Go to Settings → Staff / admin and turn the switch on.",
    "",
    `Open app: ${APP_URL}`,
    `Need help? ${SUPPORT_EMAIL}`,
  ]
    .filter((line) => line !== "")
    .join("\n");

  const sectionsHtml = `<tr>
            <td style="padding:8px 28px 16px 28px;font-family:Arial,Helvetica,sans-serif;font-size:15px;line-height:1.55;color:${GOLD.ink};">
              <ol style="margin:0;padding-left:22px;">
                <li style="margin:0 0 8px 0;">Sign in with <strong>${escapeHtml(email)}</strong> (verify the address if prompted).</li>
                <li style="margin:0 0 8px 0;">Open <strong>Settings → Staff / admin</strong> and turn the switch on.</li>
              </ol>
              ${
                pack
                  ? `<p style="margin:12px 0 0 0;">Accepting applies the <strong>${escapeHtml(pack)}</strong> privilege pack automatically.</p>`
                  : ""
              }
              ${
                expiryLine
                  ? `<p style="margin:12px 0 0 0;color:${GOLD.muted};">${escapeHtml(expiryLine)}</p>`
                  : ""
              }
            </td>
          </tr>`;

  return buildBrandedShell({
    subject,
    preheader: "Accept your gudgide Admin invite in Settings.",
    headline: "Admin invite",
    lead: placement
      ? `You are invited to join ${placement} on the gudgide Admin console.`
      : "You are invited to the gudgide Admin console.",
    metaLine: email ? `Invite for ${email}` : "Staff invite",
    highlightTitle: "Next step",
    highlightHtml: `<p style="margin:0;font-family:Arial,Helvetica,sans-serif;font-size:22px;font-weight:700;color:#ffffff;">Settings → Staff / admin</p>`,
    highlightHint: "Use the same email address this message was sent to.",
    sectionsHtml,
    ctaLabel: "Open gudgide",
    ctaUrl: APP_URL,
    footerNote: SECURITY_FOOTER_NOTE,
    heroVariant: "security",
    text,
  });
}

function buildMfaBackupCodesEmail(opts) {
  const email = String(opts.email || "").trim().toLowerCase();
  const codes = Array.isArray(opts.codes)
    ? opts.codes.map((c) => String(c || "").trim()).filter(Boolean)
    : [];
  const listText = codes.map((c) => `  ${c}`).join("\n");
  const listHtml = codes
    .map(
      (c) =>
        `<li style="margin:0 0 8px 0;font-family:ui-monospace,Menlo,Consolas,monospace;font-size:16px;letter-spacing:0.04em;color:${GOLD.ink};"><strong>${escapeHtml(c)}</strong></li>`
    )
    .join("");
  const subject = "Your gudgide Admin backup codes";
  const text = [
    "Admin MFA backup codes",
    "",
    "Save these one-time codes somewhere safe. Each code signs you in once if you lose your authenticator app.",
    email ? `Account: ${email}` : "",
    "",
    listText,
    "",
    "Anyone with a code can finish sign-in for this staff account — do not forward this email.",
    `Open Security settings: ${APP_URL}`,
    `Need help? ${SUPPORT_EMAIL}`,
  ]
    .filter((line) => line !== "")
    .join("\n");

  return buildBrandedShell({
    subject,
    preheader: "Save your one-time Admin MFA backup codes.",
    headline: "Backup codes",
    lead: "Use one of these codes on the Verify it’s you screen if you cannot open your authenticator. Each code works once.",
    metaLine: email ? `Account ${email}` : "Admin MFA",
    highlightTitle: "Codes issued",
    highlightHtml: `<p style="margin:0;font-family:Arial,Helvetica,sans-serif;font-size:28px;font-weight:700;color:#ffffff;">${codes.length}</p>`,
    highlightHint: "Store them offline — regenerating invalidates unused codes.",
    sectionsHtml: `<tr>
            <td style="padding:8px 28px 8px 28px;">
              <ul style="margin:0;padding-left:22px;">${listHtml}</ul>
              <p style="margin:16px 0 0 0;font-family:Arial,Helvetica,sans-serif;font-size:14px;line-height:1.55;color:${GOLD.ink};">
                Treat these like a password. gudgide never asks you to paste them into chat.
              </p>
            </td>
          </tr>`,
    ctaLabel: "Open Staff Security",
    ctaUrl: APP_URL,
    footerNote: SECURITY_FOOTER_NOTE,
    heroVariant: "security",
    text,
  });
}

module.exports = {
  buildPartnershipRequestEmail,
  GOLD,
  CID,
  APP_URL,
  SUPPORT_EMAIL,
  SITE_URL,
  REPORTING_EMAIL,
  escapeHtml,
  emailAttachments,
  buildBrandedShell,
  marketingTrioHtml,
  buildSignupWelcomeEmail,
  buildOtpOpsReportEmail,
  buildSignupOpsReportEmail,
  buildPaymentOpsReportEmail,
  buildPaymentEmail,
  buildAlertEmail,
  buildMemberReportEmail,
  buildFeedbackOpsReportEmail,
  buildAccountDeletionCoolingOffEmail,
  buildAccountDeletionOpsReportEmail,
  buildPlanExpiryReminderEmail,
  buildCountryLaunchEmail,
  buildPasswordResetEmail,
  buildEmailChangeEmail,
  buildMfaBackupCodesEmail,
  buildStaffInviteEmail,
};
