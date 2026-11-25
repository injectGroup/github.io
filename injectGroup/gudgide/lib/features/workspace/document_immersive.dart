import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gudgide/core/app_haptics.dart';
import 'package:gudgide/features/workspace/passport/digital_passport_flip_book.dart';

/// Shared immersive chrome for digital document viewers (passport / ID cards).
///
/// Why: landscape flip should remove headers and menus so the document can
/// fill the screen; portrait and Pages mode keep normal shell chrome.
class DocumentImmersive {
  DocumentImmersive._();

  static bool _lastApplied = false;

  /// True when Flip mode should hide all app chrome (landscape / open-book).
  static bool shouldHideChrome(
    BuildContext context, {
    required bool flipMode,
  }) {
    if (!flipMode) return false;
    return DigitalPassportFlipBook.hideFlipChrome(context);
  }

  static Future<void> apply(bool immersive) async {
    if (immersive == _lastApplied) return;
    _lastApplied = immersive;
    try {
      if (immersive) {
        await AppHaptics.selection();
        await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      } else {
        await SystemChrome.setEnabledSystemUIMode(
          SystemUiMode.edgeToEdge,
        );
      }
    } catch (e) {
      debugPrint('document_immersive_system_ui_failed: ${e.runtimeType}');
    }
  }

  static Future<void> restore() => apply(false);
}
