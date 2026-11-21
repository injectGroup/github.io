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

// Why: until live checkout ships, every member is treated as Plus. A const (not
// env) so the server and the app switch together in one reviewed change.
// Mirrors plusForAllUntilPayments in lib/core/feature_flags.dart.
// Why false: Apple IAP confirmApplePurchase grants planTier — keep in step
// with FeatureFlags.plusForAllUntilPayments and firestore.rules.
const PLUS_FOR_ALL_UNTIL_PAYMENTS = false;

module.exports = {
  ADVISORS_ENABLED,
  COMPANY_LISTINGS_ENABLED,
  PLUS_FOR_ALL_UNTIL_PAYMENTS,
};
