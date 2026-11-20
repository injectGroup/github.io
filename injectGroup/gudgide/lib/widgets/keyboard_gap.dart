import 'package:flutter/widgets.dart';

/// True while the on-screen keyboard covers the bottom edge.
bool isKeyboardOpen(BuildContext context) =>
    MediaQuery.viewInsetsOf(context).bottom > 0;

/// Space to leave under the lowest control of a screen, sheet or composer.
///
/// Why: the resting gap (breathing room above the home indicator or floating
/// nav) reads as a dead band once the keyboard covers the bottom edge, so with
/// the keyboard up the control sits just above it instead.
double keyboardAwareGap(
  BuildContext context, {
  double resting = 16,
  double withKeyboard = 4,
}) => isKeyboardOpen(context) ? withKeyboard : resting;
