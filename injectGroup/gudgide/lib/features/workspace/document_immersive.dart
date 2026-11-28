import 'package:material_ui/material_ui.dart';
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

/// Compact Close control for immersive document flip (AppBar is hidden).
///
/// Why: edge-to-edge flip must stay exit-able without long-press or hunting
/// chrome; keep page-turn drags free by using a small top-leading hit target.
class DocumentImmersiveCloseControl extends StatelessWidget {
  const DocumentImmersiveCloseControl({
    super.key,
    this.onPressed,
  });

  /// Defaults to [Navigator.maybePop] when omitted.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      child: Align(
        alignment: Alignment.topLeft,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
          child: Material(
            color: scheme.surface.withValues(alpha: 0.82),
            elevation: 1,
            shadowColor: Colors.black45,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: IconButton(
              tooltip: 'Close',
              icon: const Icon(Icons.close),
              onPressed: () async {
                await AppHaptics.selection();
                if (onPressed != null) {
                  onPressed!();
                  return;
                }
                if (context.mounted) {
                  await Navigator.of(context).maybePop();
                }
              },
            ),
          ),
        ),
      ),
    );
  }
}
