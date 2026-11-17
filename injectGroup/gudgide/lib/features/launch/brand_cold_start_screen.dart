import 'package:flutter/material.dart';
import 'package:gudgide/widgets/brand_mark.dart';

/// Full-screen black brand beat that handoffs from the native splash.
///
/// Why: iOS/Android launch screens are static. This is the first Flutter paint
/// that continues the brand story (hands meet → medium **gudgide**) while auth
/// restore can finish in parallel — replacing an unbranded spinner.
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

  /// Matches native `launch_background` / LaunchScreen black field.
  static const backgroundColor = Color(0xFF000000);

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
