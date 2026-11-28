import 'package:flutter/widgets.dart';
import 'package:gudgide/core/adaptive/breakpoints.dart';
import 'package:gudgide/core/adaptive/folding_info.dart';

/// Snapshot of available size + fold posture for shell / TwoPane decisions.
@immutable
class AdaptiveWindow {
  const AdaptiveWindow({
    required this.size,
    required this.breakpoint,
    required this.folding,
  });

  final Size size;
  final AdaptiveBreakpoint breakpoint;
  final FoldingInfo folding;

  bool get isCompact => breakpoint == AdaptiveBreakpoint.compact;
  bool get isMediumOrWider =>
      breakpoint == AdaptiveBreakpoint.medium ||
      breakpoint == AdaptiveBreakpoint.expanded;
  bool get isExpanded => breakpoint == AdaptiveBreakpoint.expanded;

  /// Side NavigationRail: medium+ width or a separating vertical hinge.
  bool get useNavigationRail =>
      isMediumOrWider || folding.hasSeparatingVerticalHinge;

  /// Prefer list|detail TwoPane on expanded width or any separating hinge/fold.
  bool get useTwoPane =>
      isExpanded ||
      folding.hasSeparatingFeature ||
      folding.isTabletop ||
      folding.isBook;

  /// Wider than tall — prefer over [MediaQuery.orientationOf] for layout.
  bool get isLandscapeAspect => size.width > size.height;

  factory AdaptiveWindow.of(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return AdaptiveWindow(
      size: size,
      breakpoint: AdaptiveBreakpoints.ofWidth(size.width),
      folding: FoldingInfo.fromMediaQuery(context),
    );
  }

  /// Test / synthetic constructor from size + features.
  factory AdaptiveWindow.from({
    required Size size,
    FoldingInfo folding = FoldingInfo.none,
  }) {
    return AdaptiveWindow(
      size: size,
      breakpoint: AdaptiveBreakpoints.ofWidth(size.width),
      folding: folding,
    );
  }
}
