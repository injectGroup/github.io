import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Prefer painting bullets instead of Flutter [TextField.obscureText] on phones.
///
/// Why: `obscureText: true` asks the OS for a password InputType (and on Flutter
/// web, `type=password`). On many iOS/Android keyboards — native apps and mobile
/// browsers — that layout only offers letters and numbers; the symbols pane is
/// missing or empty, so members cannot type `#`, `@`, `!`. Desktop web keeps
/// platform obscure so password managers still see `type=password`.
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
/// [TextInputType.text].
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
