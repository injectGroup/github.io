import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:flutter/widgets.dart';

/// Parsed hinge/fold posture from [MediaQuery.displayFeatures].
///
/// Maps Android WindowManager / Flutter display-feature concepts so layouts
/// can avoid the crease and detect tabletop / book poses without orientation
/// alone.
@immutable
class FoldingInfo {
  const FoldingInfo({
    this.separatingFeature,
    this.isTabletop = false,
    this.isBook = false,
  });

  /// Empty — no fold/hinge overlapping the window.
  static const none = FoldingInfo();

  /// First separating fold or hinge, if any.
  final DisplayFeature? separatingFeature;

  /// HALF_OPENED with a horizontal fold (controls below, content above).
  final bool isTabletop;

  /// HALF_OPENED with a vertical fold (left | right panes).
  final bool isBook;

  bool get hasSeparatingFeature => separatingFeature != null;

  /// Vertical crease that splits the window into left/right regions.
  bool get hasSeparatingVerticalHinge {
    final f = separatingFeature;
    if (f == null) return false;
    return f.bounds.height >= f.bounds.width * 2;
  }

  /// Horizontal crease (tabletop-style split).
  bool get hasSeparatingHorizontalHinge {
    final f = separatingFeature;
    if (f == null) return false;
    return f.bounds.width >= f.bounds.height * 2;
  }

  /// Builds from the current [MediaQuery] display features.
  factory FoldingInfo.fromMediaQuery(BuildContext context) {
    return FoldingInfo.fromFeatures(MediaQuery.displayFeaturesOf(context));
  }

  /// Builds from an explicit feature list (tests + synthetic MediaQuery).
  factory FoldingInfo.fromFeatures(List<DisplayFeature> features) {
    DisplayFeature? separating;
    for (final f in features) {
      final isFoldOrHinge = f.type == DisplayFeatureType.fold ||
          f.type == DisplayFeatureType.hinge;
      if (!isFoldOrHinge) continue;
      final halfOpened = f.state == DisplayFeatureState.postureHalfOpened;
      final tall = f.bounds.height >= f.bounds.width * 2 && f.bounds.width > 0;
      final wide = f.bounds.width >= f.bounds.height * 2 && f.bounds.height > 0;
      // Hinge always separates when present; fold separates when half-opened
      // or when bounds clearly divide the surface.
      final separates = f.type == DisplayFeatureType.hinge ||
          halfOpened ||
          tall ||
          wide;
      if (!separates) continue;
      separating = f;
      break;
    }

    if (separating == null) return FoldingInfo.none;

    final halfOpened =
        separating.state == DisplayFeatureState.postureHalfOpened;
    final vertical =
        separating.bounds.height >= separating.bounds.width * 2;
    final horizontal =
        separating.bounds.width >= separating.bounds.height * 2;

    return FoldingInfo(
      separatingFeature: separating,
      isTabletop: halfOpened && horizontal,
      isBook: halfOpened && vertical,
    );
  }
}
