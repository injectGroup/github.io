/// Compile-time switches for features hidden from v1 until the app has passed
/// the Apple App Store review as an AI and community platform.
///
/// Why const (not remote config): the code paths must be absent from the
/// reviewed build, and re-enabling is a deliberate release, not a toggle.
/// Post-gate work is tracked on the Yuzu board ("After Apple gate" tasks).
abstract final class FeatureFlags {
  /// Until full subscription checkout ships for every corridor/platform,
  /// every member gets Plus access (Stages 2–7, Journey chat rooms, and the
  /// Plus AI allowance). Mirrors `PLUS_FOR_ALL_UNTIL_PAYMENTS` in
  /// functions/lib/featureFlags.js and `isPlusMember()` in firestore.rules.
  /// Turn all three off together when paid entitlement is the only path.
  /// Why true: iOS IAP alone is not enough — keep the product open until
  /// subscription is implemented end-to-end for all members.
  static const bool plusForAllUntilPayments = true;

  /// Human advisors: paid sessions, Journey advisor checkpoints, human
  /// support requests, and paid 1:1 mentorship listings.
  static const bool advisors = false;

  /// Company and partner features in Discover: contact and booking requests,
  /// Agency desk follow-up, sponsored listings.
  static const bool companyListings = false;

  /// Organization layer (live departments, meetings, targets, promotions).
  /// Why: after Apple gate only — keep false in the review build.
  /// Server mirror: `GUDGIDE_FEATURE_ORGANIZATION=1` in functions/lib/featureFlags.js.
  /// Flip only after employment-law checklist in docs/design/organization-layer.md.
  static const bool organization = false;
}
