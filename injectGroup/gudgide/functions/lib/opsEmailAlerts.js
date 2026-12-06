/**
 * Ops-inbox email routing for staff / super admin.
 *
 * Why: each admin chooses categories on Staff settings
 * (`users/{uid}.opsEmailAlerts.<category> === true`). Missing keys mean OFF
 * for every role — including super admin. Shared `config/opsEmailAlerts` is
 * no longer the gate. Falls back to team@ only when nobody opted in.
 */

const CATEGORIES = Object.freeze([
  "escalation",
  "moderation",
  "reports",
  "feedback",
  "knowledge",
  "payment",
  "signup",
  "deletion",
]);

/** Shared mailbox fallback when no opted-in personal inbox resolves. */
const FALLBACK_REPORTING_EMAIL = "team@gudgide.com";

/**
 * Map an outbound ops mail to a Staff-profile toggle id.
 * @param {{ kind?: string, reason?: string } | string} opts
 */
function resolveOpsEmailCategory(opts) {
  // Why: string callers pass either a category id or an emitter type alias
  // (`otp_sent`, `subscription`); object callers also pass `reason` for corpus.
  const kind =
    typeof opts === "string"
      ? String(opts || "").trim()
      : String(opts?.kind || "").trim();
  const reason =
    typeof opts === "string" ? "" : String(opts?.reason || "").trim();

  if (
    reason === "corpus_change_tier1" ||
    reason === "partner_price_jump" ||
    kind === "knowledge"
  ) {
    return "knowledge";
  }
  if (
    kind === "ai_reply_report" ||
    kind === "member_report" ||
    kind === "reports"
  ) {
    return "reports";
  }
  if (
    kind === "moderation" ||
    kind === "moderation_flag" ||
    kind === "moderation_strike"
  ) {
    return "moderation";
  }
  if (kind === "feedback" || kind === "email_operators") return "feedback";
  if (kind === "payment" || kind === "subscription") return "payment";
  if (kind === "signup" || kind === "otp-sent" || kind === "otp_sent") {
    return "signup";
  }
  if (
    kind === "deletion" ||
    kind === "account_deletion" ||
    kind === "account_rights"
  ) {
    return "deletion";
  }
  if (
    kind === "knowledge_review" ||
    kind === "partner_price_jump" ||
    kind === "build_solution"
  ) {
    return "knowledge";
  }
  if (kind === "escalation" || kind === "private_ai_reply") return "escalation";
  if (CATEGORIES.includes(kind)) return kind;
  return "escalation";
}

function normalizeOpsEmail(raw) {
  return String(raw || "")
    .trim()
    .toLowerCase();
}

/**
 * Opt-in only — explicit true. Missing map / key = off (all roles).
 * @param {Record<string, unknown> | null | undefined} userData
 * @param {string} category
 */
function staffCategoryEnabled(userData, category) {
  const prefs = userData?.opsEmailAlerts;
  if (!prefs || typeof prefs !== "object") return false;
  return prefs[category] === true;
}

/**
 * @param {FirebaseFirestore.QuerySnapshot} snap
 * @param {(data: FirebaseFirestore.DocumentData) => boolean} include
 * @param {Set<string>} into
 */
function collectEmails(snap, include, into) {
  for (const doc of snap.docs) {
    const data = doc.data() || {};
    if (!include(data)) continue;
    const email = normalizeOpsEmail(data.email);
    if (email) into.add(email);
  }
}

/**
 * Resolve personal inboxes for an ops category.
 * Super admin and staff both need the category enabled on their profile.
 * Falls back to bootstrap email, then team@, when nobody opted in.
 *
 * @param {FirebaseFirestore.Firestore} db
 * @param {{ kind?: string, reason?: string } | string} opts
 * @returns {Promise<string[]>}
 */
async function resolveOpsEmailRecipients(db, opts) {
  const category = resolveOpsEmailCategory(opts);
  const emails = new Set();

  try {
    const supers = await db
      .collection("users")
      .where("roles", "array-contains", "superAdmin")
      .get();
    collectEmails(
      supers,
      (data) => staffCategoryEnabled(data, category),
      emails
    );
  } catch (err) {
    console.warn(
      "ops_email_super_query_failed",
      err?.message || String(err),
      category
    );
  }

  try {
    const staff = await db
      .collection("users")
      .where("roles", "array-contains", "staff")
      .get();
    collectEmails(
      staff,
      (data) => {
        const roles = Array.isArray(data.roles) ? data.roles : [];
        // Why: dual-role users already considered in the superAdmin query.
        if (roles.includes("superAdmin")) return false;
        return staffCategoryEnabled(data, category);
      },
      emails
    );
  } catch (err) {
    console.warn(
      "ops_email_staff_query_failed",
      err?.message || String(err),
      category
    );
  }

  if (emails.size === 0) {
    try {
      const boot = await db.collection("config").doc("adminBootstrap").get();
      const fallback = normalizeOpsEmail(boot.data()?.superAdminEmail);
      if (fallback) emails.add(fallback);
    } catch (err) {
      console.warn(
        "ops_email_bootstrap_read_failed",
        err?.message || String(err),
        category
      );
    }
  }

  if (emails.size === 0) {
    emails.add(FALLBACK_REPORTING_EMAIL);
  }

  return [...emails];
}

/**
 * True when at least one recipient would receive this ops mail.
 * Prefer resolveOpsEmailRecipients + fan-out; kept for call-site gates.
 *
 * @param {FirebaseFirestore.Firestore} db
 * @param {{ kind?: string, reason?: string } | string} opts
 * @returns {Promise<boolean>}
 */
async function shouldSendOpsEmail(db, opts) {
  const recipients = await resolveOpsEmailRecipients(db, opts);
  return recipients.length > 0;
}

module.exports = {
  CATEGORIES,
  FALLBACK_REPORTING_EMAIL,
  resolveOpsEmailCategory,
  staffCategoryEnabled,
  resolveOpsEmailRecipients,
  shouldSendOpsEmail,
};
