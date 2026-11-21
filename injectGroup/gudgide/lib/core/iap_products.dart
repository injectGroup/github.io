/// App Store / Play product ids for gudgide Plus.
///
/// Why: one id for both stores keeps Plan and Functions aligned. Create the
/// matching auto-renewable subscription in App Store Connect (and Play later)
/// before the Upgrade button can load a store price.
abstract final class IapProducts {
  /// Monthly auto-renewable Plus subscription.
  static const String plusMonthly = 'com.gudgide.gudgide.plus.monthly';

  static const Set<String> all = {plusMonthly};
}
