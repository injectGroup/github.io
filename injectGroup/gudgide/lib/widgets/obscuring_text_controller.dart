import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Prefer painting bullets instead of Flutter [TextField.obscureText] on phones.
///
/// # Contract (do not regress — Cursor + humans)
///
/// Members must enter passwords with special characters (`#`, `@`, `!`, …) on
/// iPhone and Android, including Flutter **web** on those phones. Flutter
/// `obscureText: true` asks the OS for a password InputType (web: `type=password`).
/// On many devices that keyboard only shows letters and numbers — the symbols
/// pane is missing or empty — so register / sign-in fails for symbol passwords.
///
/// **Phones (native + mobile web):** return `true` here; pair with
/// [ObscuringTextController], `obscureText: false`, and [TextInputType.text].
/// **Desktop web / desktop OS:** return `false` so password managers still see
/// a platform password field.
///
/// Forbidden regressions (seen in past agent edits):
/// - `if (kIsWeb) return false;` — breaks mobile Safari/Chrome
/// - `obscureText: true` on phone password steps “for security”
/// - `TextInputType.visiblePassword` or email keyboard on secret steps
///
/// See `.cursor/rules/gudgide-password-keyboard.mdc` and `AGENTS.md`.
bool preferSoftPasswordObscure() {
  // Why: on Flutter web, [defaultTargetPlatform] follows the browser UA
  // (iPhone Safari → iOS, Android Chrome → android). Do not special-case
  // `kIsWeb` to false — that left mobile web on a symbols-poor password keyboard.
  return defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.android;
}

/// Controller that can mask the display while keeping a plain-text keyboard.
///
/// The real value stays in [text]; [buildTextSpan] paints [obscuringCharacter]
/// per grapheme when [softObscure] is on. Pair with `obscureText: false` and
/// [TextInputType.text] whenever [preferSoftPasswordObscure] is true.
///
/// Do not replace this with platform [TextField.obscureText] on phones — that
/// reintroduces the password keyboard without a usable symbols pane.
class ObscuringTextController extends TextEditingController {
  ObscuringTextController({super.text, this.obscuringCharacter = '•'});

  final String obscuringCharacter;

  bool _softObscure = false;

  bool get softObscure => _softObscure;

  /// Updates the mask without [notifyListeners] — call from `build` / `setState`
  /// so the parent rebuild paints bullets without a mid-build notification.
  void applySoftObscure(bool value) {
    _softObscure = value;
  }

  set softObscure(bool value) {
    if (_softObscure == value) return;
    _softObscure = value;
    notifyListeners();
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    if (!_softObscure || text.isEmpty) {
      return super.buildTextSpan(
        context: context,
        style: style,
        withComposing: withComposing,
      );
    }
    // Why: one bullet per user-perceived character (emoji / ZWJ stay one unit).
    final masked = obscuringCharacter * text.characters.length;
    return TextSpan(style: style, text: masked);
  }
}
