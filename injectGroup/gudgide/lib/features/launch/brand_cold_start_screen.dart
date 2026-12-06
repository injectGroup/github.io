import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/widgets/brand_mark.dart';

/// Full-screen gold brand beat that handoffs from the native splash.
///
/// Why: iOS/Android/web launch plates are static (open hands). This is the
/// first Flutter paint that continues the brand story (hands approach → clasp
/// → medium **gudgide**) while auth restore can finish in parallel.
class BrandColdStartScreen extends StatelessWidget {
  const BrandColdStartScreen({
    super.key,
    required this.onComplete,
    this.logoSize = 112,
  });

  /// Fired once when the hands + wordmark sequence finishes (or immediately
  /// under reduced motion).
  final VoidCallback onComplete;

  final double logoSize;

  /// Brand gold; must match native `launch_background` / LaunchScreen fill.
  static const backgroundColor = GudGideColors.primary;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      body: SafeArea(
        child: Center(
          child: GudGideAnimatedLaunchBrandMark(
            logoSize: logoSize,
            forceWhite: true,
            centered: true,
            wordmarkColor: Colors.white,
            wordmarkFontSize: 28,
            onComplete: onComplete,
          ),
        ),
      ),
    );
  }
}
