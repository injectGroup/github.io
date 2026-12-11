/// Compile-time switches for features hidden from v1 until the app has passed
/// the Apple App Store review as an AI and community platform.
///
/// Why const (not remote config): the code paths must be absent from the
/// reviewed build, and re-enabling is a deliberate release, not a toggle.
/// Post-gate work is tracked on the Yuzu board ("After Apple gate" tasks).
abstract final class FeatureFlags {
  /// When true, every member counts as Plus (Stages 2–7, Journey chat rooms,
  /// Plus AI allowance) without a paid entitlement. Mirrors
  /// `PLUS_FOR_ALL_UNTIL_PAYMENTS` in functions/lib/featureFlags.js and
  /// `isPlusMember()` in firestore.rules — keep all three in step.
  /// Why false: Apple Plus IAP (`com.gudgide.gudgide.plus.monthly`) is live;
  /// App Review must see Free → Upgrade / Restore. Web/Play rails remain
  /// follow-ups. Staff/superAdmin are subscription-exempt via roles; Ops can
  /// still grant Plus to members via Admin / grantPlan.js.
  static const bool plusForAllUntilPayments = false;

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

  /// Admin Insights → Ask Insights (staff_insights Vertex surface).
  /// Server: `GUDGIDE_FEATURE_ADMIN_ASK_INSIGHTS` (default on unless set to 0).
  /// Why true: staff-only; gated by insights privilege on the callable.
  static const bool adminAskInsights = true;

  /// Journey Between Stages wait-room (JRN-001 P0). True ships the daily job
  /// for members who cleared in-app tasks and wait on real-world dates.
  static const bool betweenStages = true;

  /// Allow stage-level self_attested completion (veterans). No Axis A weight.
  static const bool journeySelfAttest = true;

  /// Tier 2 confirmation scaffolding (booking/clinic ref shape checks).
  /// Why: partners are not live — validate refs client/server without clinic APIs.
  static const bool journeyTier2Scaffolding = true;

  /// Optional full-screen Guided path on Journey (Overview remains default).
  static const bool journeyGuidedPath = true;
}

