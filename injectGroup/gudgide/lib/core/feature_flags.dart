/// Compile-time switches for features hidden from v1 until the app has passed
/// the Apple App Store review as an AI and community platform.
///
/// Why const (not remote config): the code paths must be absent from the
/// reviewed build, and re-enabling is a deliberate release, not a toggle.
/// Post-gate work is tracked on the Yuzu board ("After Apple gate" tasks).
abstract final class FeatureFlags {
  /// Human advisors: paid sessions, Journey advisor checkpoints, human
  /// support requests, and paid 1:1 mentorship listings.
  static const bool advisors = false;

  /// Company and partner features in Discover: contact and booking requests,
  /// Agency desk follow-up, sponsored listings.
  static const bool companyListings = false;
}
