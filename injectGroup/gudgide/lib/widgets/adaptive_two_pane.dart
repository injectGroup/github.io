import 'package:dual_screen/dual_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/adaptive/adaptive.dart';

/// List|detail (or section|content) that snaps to a hinge when present.
///
/// On compact single-screen windows only [startPane] is shown unless
/// [forceBoth] is true. Expanded / separating-fold windows show both panes.
class AdaptiveTwoPane extends StatelessWidget {
  const AdaptiveTwoPane({
    super.key,
    required this.startPane,
    required this.endPane,
    this.paneProportion = 0.4,
    this.forceBoth = false,
    this.direction = Axis.horizontal,
  });

  final Widget startPane;
  final Widget endPane;
  final double paneProportion;

  /// When true, always show both panes (e.g. tests).
  final bool forceBoth;

  final Axis direction;

  @override
  Widget build(BuildContext context) {
    final window = AdaptiveWindow.of(context);
    final showBoth = forceBoth || window.useTwoPane;
    return TwoPane(
      startPane: startPane,
      endPane: endPane,
      paneProportion: paneProportion,
      direction: window.folding.isTabletop ||
              window.folding.hasSeparatingHorizontalHinge
          ? Axis.vertical
          : direction,
      panePriority:
          showBoth ? TwoPanePriority.both : TwoPanePriority.start,
    );
  }
}
