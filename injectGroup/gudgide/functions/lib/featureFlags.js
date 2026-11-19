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

module.exports = { ADVISORS_ENABLED, COMPANY_LISTINGS_ENABLED };
