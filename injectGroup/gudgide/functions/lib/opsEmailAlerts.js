/**
 * Shared ops-inbox email gates for team@gudgide.com.
 * Why: Staff profile toggles which attention categories still email the shared
 * mailbox. Missing config / missing keys mean ON (ship stays fully loud).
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

/**
 * Map an outbound ops mail to a Staff-profile toggle id.
 * @param {{ kind?: string, reason?: string } | string} opts
 */
function resolveOpsEmailCategory(opts) {
  if (typeof opts === "string") {
    const raw = opts.trim();
    if (CATEGORIES.includes(raw)) return raw;
    return "escalation";
  }
  const kind = String(opts?.kind || "").trim();
  const reason = String(opts?.reason || "").trim();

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
  if (kind === "moderation") return "moderation";
  if (kind === "feedback" || kind === "email_operators") return "feedback";
  if (kind === "payment") return "payment";
  if (kind === "signup" || kind === "otp-sent" || kind === "otp_sent") {
    return "signup";
  }
  if (kind === "deletion" || kind === "account_deletion") return "deletion";
  if (kind === "escalation") return "escalation";
  if (CATEGORIES.includes(kind)) return kind;
  return "escalation";
}

/**
 * @param {FirebaseFirestore.Firestore} db
 * @param {{ kind?: string, reason?: string } | string} opts
 * @returns {Promise<boolean>}
 */
async function shouldSendOpsEmail(db, opts) {
  const category = resolveOpsEmailCategory(opts);
  try {
    const snap = await db.collection("config").doc("opsEmailAlerts").get();
    if (!snap.exists) return true;
    const data = snap.data() || {};
    return data[category] !== false;
  } catch (err) {
    console.warn(
      "ops_email_prefs_read_failed",
      err?.message || String(err),
      category
    );
    // Why: prefer noisy over silent when prefs cannot be read.
    return true;
  }
}

module.exports = {
  CATEGORIES,
  resolveOpsEmailCategory,
  shouldSendOpsEmail,
};
