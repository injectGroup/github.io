import 'dart:async';

import 'package:flutter/widgets.dart';

import 'native_tab_bar_shell.dart';

/// Notifies listeners when the root [Navigator] pushes/pops/removes/replaces
/// routes. Register on your app's navigator observers:
///
/// ```dart
/// router.delegate(
///   navigatorObservers: () => [LiquidGlassNavigatorObserver.instance],
/// )
/// ```
///
/// [LiquidGlassTabScaffold] listens to this automatically so the native tab
/// bar can hide/show after the navigator has applied the new stack (and
/// [ModalRoute.isCurrent] is up to date).
class LiquidGlassNavigatorObserver extends NavigatorObserver
    with ChangeNotifier {
  LiquidGlassNavigatorObserver._() {
    // Runs on every app start, including hot restart — and before any tab
    // host mounts — so a native bar left over from the previous isolate
    // can't linger on routes that never install one (PIN, splash).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(LiquidGlassNativeTabShell.instance.discardStaleOverlay());
    });
  }

  static final LiquidGlassNavigatorObserver instance =
      LiquidGlassNavigatorObserver._();

  void _notify() => notifyListeners();

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _notify();

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _notify();

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _notify();

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      _notify();
}
