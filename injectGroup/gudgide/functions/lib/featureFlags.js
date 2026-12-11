/**
 * Server-side switches for features hidden from v1 until the Apple App Store
 * gate is passed. Mirrors lib/core/feature_flags.dart on the client.
 *
 * Why env (not Firestore): flipping these is a deliberate deploy, and defaults
 * must be "off" so a missing variable can never expose an unfinished service.
 */
const ADVISORS_ENABLED = process.env.GUDGIDE_FEATURE_ADVISORS === "1";
const COMPANY_LISTINGS_ENABLED =
  process.env.GUDGIDE_FEATURE_COMPANY_LISTINGS === "1";

// Why: Organization hub (live depts, meetings, OKRs, promotions) stays off
// until counsel/ops own the employment checklist. Mirrors
// FeatureFlags.organization in lib/core/feature_flags.dart — keep false for
// App Store Path A; flip only as a deliberate deploy after gate.
const ORGANIZATION_ENABLED =
  process.env.GUDGIDE_FEATURE_ORGANIZATION === "1";

// Why: Admin Ask Insights (staff_insights). Default on for staff builds;
// set GUDGIDE_FEATURE_ADMIN_ASK_INSIGHTS=0 to disable server-side.
const ADMIN_ASK_INSIGHTS_ENABLED =
  process.env.GUDGIDE_FEATURE_ADMIN_ASK_INSIGHTS !== "0";

// Why: const (not env) so server and app switch together in one reviewed change.
// Mirrors plusForAllUntilPayments in lib/core/feature_flags.dart and
// firestore.rules plusForAllUntilPayments() — keep all three in step.
// Why false: Apple Plus IAP is live; App Review must exercise Free → Upgrade.
const PLUS_FOR_ALL_UNTIL_PAYMENTS = false;

module.exports = {
  ADVISORS_ENABLED,
  COMPANY_LISTINGS_ENABLED,
  ORGANIZATION_ENABLED,
  ADMIN_ASK_INSIGHTS_ENABLED,
  PLUS_FOR_ALL_UNTIL_PAYMENTS,
};
