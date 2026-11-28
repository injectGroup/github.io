/// Shared window-size tokens for foldables, tablets, and iPhone Duo inner display.
///
/// Why: Admin and Discover used ad-hoc 520–900 thresholds. Centralize so shell
/// chrome and TwoPane decisions stay consistent across tabs.
enum AdaptiveBreakpoint {
  /// Phone outer display / narrow window — liquid bottom nav.
  compact,

  /// Unfolded foldable / small tablet — NavigationRail.
  medium,

  /// Large unfolded / desktop-like — rail + prefer TwoPane.
  expanded,
}

/// Logical-pixel thresholds (Material large-screen guidance).
abstract final class AdaptiveBreakpoints {
  static const double mediumMinWidth = 600;
  static const double expandedMinWidth = 840;

  /// Maps a window width to a breakpoint token.
  static AdaptiveBreakpoint ofWidth(double width) {
    if (width >= expandedMinWidth) return AdaptiveBreakpoint.expanded;
    if (width >= mediumMinWidth) return AdaptiveBreakpoint.medium;
    return AdaptiveBreakpoint.compact;
  }

  /// True when [width] is at least medium (rail-friendly).
  static bool isMediumOrWider(double width) => width >= mediumMinWidth;

  /// True when [width] is at least expanded (TwoPane preferred).
  static bool isExpanded(double width) => width >= expandedMinWidth;
}
