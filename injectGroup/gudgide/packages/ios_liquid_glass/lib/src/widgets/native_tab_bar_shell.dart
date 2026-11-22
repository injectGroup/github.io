import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;

import '../../ios_liquid_glass_platform_interface.dart';
import '../models/liquid_glass_native_tab.dart';
import '../platform/liquid_glass_platform.dart';
import '../theme/liquid_glass_theme.dart';

/// Normalizes a route string for tab matching: strips bracket/quote noise,
/// keeps only the URI path, and drops a trailing slash.
String normalizeTabRoutePath(String path) {
  final cleaned = path.replaceAll(RegExp(r"[\[\]<>']+"), '');
  final uri = Uri.tryParse(cleaned);
  var normalized = uri?.path ?? cleaned;
  if (normalized.length > 1 && normalized.endsWith('/')) {
    normalized = normalized.substring(0, normalized.length - 1);
  }
  return normalized;
}

/// Route-driven visibility rules for the native tab shell.
///
/// [tabRoutePaths] is index-aligned with the installed tabs: navigating to
/// `tabRoutePaths[i]` shows the bar with tab `i` selected.
/// [auxiliaryVisiblePaths] are routes that keep the bar visible but with no
/// tab selected (e.g. a profile screen reachable from every tab). Any other
/// route hides the bar.
@immutable
class LiquidGlassTabRoutePolicy {
  const LiquidGlassTabRoutePolicy({
    required this.tabRoutePaths,
    this.auxiliaryVisiblePaths = const {},
  });

  final List<String> tabRoutePaths;
  final Set<String> auxiliaryVisiblePaths;

  /// Tab index for [path], or null when it isn't a tab root.
  int? tabIndexForPath(String path) {
    final normalized = normalizeTabRoutePath(path);
    final index = tabRoutePaths.indexOf(normalized);
    return index >= 0 ? index : null;
  }

  /// Whether the bar should stay visible on [path].
  bool shouldShowBar(String path) {
    final normalized = normalizeTabRoutePath(path);
    return tabIndexForPath(normalized) != null ||
        auxiliaryVisiblePaths.contains(normalized);
  }
}

/// Bridges the iOS 26+ native `UITabBarController` tab bar (true system
/// Liquid Glass) into a Flutter app.
///
/// Advanced/optional module — most apps should use [LiquidGlassBottomNav]
/// instead, which renders entirely in Flutter and needs no install/uninstall
/// lifecycle. Only reach for this when you specifically want Apple's system
/// tab bar to replace Flutter's bottom navigation.
///
/// Install lazily (e.g. when your authenticated home shell mounts), not at
/// app launch — Flutter stays the window root throughout; only the tab bar
/// is overlaid, so screens that must stay plain Flutter (login, splash) are
/// unaffected and remain touchable.
final class LiquidGlassNativeTabShell {
  LiquidGlassNativeTabShell._();

  static final LiquidGlassNativeTabShell instance =
      LiquidGlassNativeTabShell._();

  /// Called when the user taps a tab in the native bar.
  ValueChanged<int>? onTabSelected;

  /// Last tab index received from iOS — useful for debugging.
  final ValueNotifier<int?> lastReceivedTabIndex = ValueNotifier<int?>(null);

  bool _initialized = false;
  bool _installed = false;
  int _tabCount = 0;
  int _modalHideCount = 0;
  bool _routeListenerAttached = false;
  bool _staleOverlayDiscarded = false;
  String? _lastRoutePath;

  bool _hostVisible = true;

  bool Function()? _shouldHideOverlay;
  Listenable? _visibilityListenable;
  VoidCallback? _visibilityListener;

  bool get isAvailable => LiquidGlassPlatform.supportsNativeTabShell;

  bool get isInstalled => _installed;

  Future<void> initialize() async {
    if (!isAvailable) return;

    try {
      await IosLiquidGlassPlatform.instance.uninstallShell();
    } on PlatformException catch (e) {
      debugPrint('LiquidGlassNativeTabShell.initialize cleanup failed: $e');
    } catch (_) {}
    _installed = false;
    _tabCount = 0;
    _modalHideCount = 0;

    if (_initialized) return;
    _initialized = true;

    IosLiquidGlassPlatform.instance.onTabSelected.listen((index) {
      lastReceivedTabIndex.value = index;
      onTabSelected?.call(index);
    });

    try {
      await IosLiquidGlassPlatform.instance.dartReady();
    } on PlatformException catch (e) {
      debugPrint('LiquidGlassNativeTabShell.initialize failed: $e');
    }
  }

  /// Overlays the system tab bar on top of Flutter (idempotent). Requires at
  /// least two [tabs]. Pass [theme] to style the bar (colors, fonts,
  /// geometry); tabs and theme can be reconfigured later with
  /// [configureTabs].
  Future<void> ensureInstalled(
    List<LiquidGlassNativeTab> tabs, {
    LiquidGlassTheme theme = LiquidGlassTheme.defaultTheme,
  }) async {
    if (!isAvailable || _installed) return;
    assert(tabs.length >= 2, 'Provide at least two tabs');

    try {
      await IosLiquidGlassPlatform.instance.installShell(
        tabs.map((tab) => tab.toChannelMap()).toList(),
      );
      _installed = true;
      _tabCount = tabs.length;
      await configureTabs(tabs, theme: theme);
      await syncVisibility();
    } on PlatformException catch (e) {
      _installed = false;
      debugPrint('LiquidGlassNativeTabShell.ensureInstalled failed: $e');
    }
  }

  /// Drops a native overlay left behind by a previous Dart isolate.
  ///
  /// Hot restart tears down Dart but keeps the iOS engine — and with it the
  /// UIKit tab bar — alive, so the bar would stay on screen even on routes
  /// that never mount a tab host (PIN, splash). Only acts while this isolate
  /// believes nothing is installed, so it can never remove a live bar.
  Future<void> discardStaleOverlay() async {
    if (!isAvailable || _staleOverlayDiscarded || _installed) return;
    _staleOverlayDiscarded = true;
    await uninstallShell();
  }

  Future<void> uninstallShell() async {
    if (!isAvailable) return;
    try {
      await IosLiquidGlassPlatform.instance.uninstallShell();
    } on PlatformException catch (e) {
      debugPrint('LiquidGlassNativeTabShell.uninstallShell failed: $e');
    } finally {
      _installed = false;
      _tabCount = 0;
      _modalHideCount = 0;
    }
  }

  Future<void> setVisible({required bool visible}) async {
    if (!isAvailable) return;
    if (visible && !_installed) return;
    try {
      await IosLiquidGlassPlatform.instance.setTabBarVisible(visible);
    } on PlatformException catch (e) {
      debugPrint('LiquidGlassNativeTabShell.setVisible failed: $e');
    }
  }

  void attachVisibilityGate({
    required bool Function() shouldHide,
    Listenable? listenable,
  }) {
    detachVisibilityGate();
    _shouldHideOverlay = shouldHide;
    if (listenable != null) {
      _visibilityListenable = listenable;
      // Sync twice: same-frame (router stack / shouldHideOverlay already
      // updated) and post-frame (ModalRoute.isCurrent only updates after
      // the Navigator rebuilds). Skipping the post-frame pass leaves the
      // native UITabBar overlay visible on pushed routes like PIN.
      _visibilityListener = () {
        unawaited(syncVisibility());
        WidgetsBinding.instance.addPostFrameCallback((_) {
          unawaited(syncVisibility());
        });
      };
      listenable.addListener(_visibilityListener!);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(syncVisibility());
    });
  }

  void detachVisibilityGate() {
    if (_visibilityListenable != null && _visibilityListener != null) {
      _visibilityListenable!.removeListener(_visibilityListener!);
    }
    _visibilityListenable = null;
    _visibilityListener = null;
    _shouldHideOverlay = null;
  }

  Future<void> syncVisibility({bool? hostVisible}) async {
    if (!isAvailable) return;
    if (hostVisible != null) _hostVisible = hostVisible;
    final bool hideOverlay = _shouldHideOverlay?.call() ?? false;
    final bool show = _hostVisible && !hideOverlay && _modalHideCount == 0;
    if (!show || _installed) {
      await setVisible(visible: show);
    }
  }

  Future<void> setSelectedIndex(int index) async {
    if (!isAvailable || !_installed) return;
    try {
      await IosLiquidGlassPlatform.instance.setSelectedIndex(index);
    } on PlatformException catch (e) {
      debugPrint('LiquidGlassNativeTabShell.setSelectedIndex failed: $e');
    }
  }

  /// Visually deselects all tabs while keeping the bar visible — use on
  /// auxiliary screens (e.g. profile) that aren't a tab root.
  Future<void> clearSelectedIndex() async {
    if (!isAvailable || !_installed) return;
    try {
      await IosLiquidGlassPlatform.instance.clearSelectedIndex();
    } on PlatformException catch (e) {
      debugPrint('LiquidGlassNativeTabShell.clearSelectedIndex failed: $e');
    }
  }

  /// Reconfigures tab titles, icons, and bar styling on the installed shell.
  /// [tabs] must match the installed tab count.
  Future<void> configureTabs(
    List<LiquidGlassNativeTab> tabs, {
    LiquidGlassTheme theme = LiquidGlassTheme.defaultTheme,
  }) async {
    if (!isAvailable || !_installed || tabs.length != _tabCount) return;
    try {
      await IosLiquidGlassPlatform.instance.configureTabs({
        'tabs': tabs.map((tab) => tab.toChannelMap()).toList(),
        'theme': theme.nativeShellChannelTheme,
      });
    } on PlatformException catch (e) {
      debugPrint('LiquidGlassNativeTabShell.configureTabs failed: $e');
    }
  }

  // ── Route-driven visibility ────────────────────────────────────────────

  /// Declares which routes correspond to tabs / keep the bar visible. Must
  /// be set before [syncVisibilityForRoute] or [attachRouteListener] can do
  /// anything useful.
  LiquidGlassTabRoutePolicy? routePolicy;

  /// Shows/hides the bar and syncs the selected tab for [path], according to
  /// [routePolicy].
  Future<void> syncVisibilityForRoute(String path) async {
    final policy = routePolicy;
    if (!isAvailable || !_installed || policy == null) return;
    final normalized = normalizeTabRoutePath(path);
    _lastRoutePath = normalized;
    final shouldShow = policy.shouldShowBar(normalized) &&
        _modalHideCount == 0 &&
        _hostVisible &&
        !(_shouldHideOverlay?.call() ?? false);
    await setVisible(visible: shouldShow);
    final tabIndex = policy.tabIndexForPath(normalized);
    if (tabIndex != null) {
      await setSelectedIndex(tabIndex);
    } else if (policy.auxiliaryVisiblePaths.contains(normalized)) {
      await clearSelectedIndex();
    }
  }

  /// Listens to a router and syncs bar visibility on every route change.
  ///
  /// Router-agnostic: pass the router's [Listenable] (for `go_router`,
  /// `router.routerDelegate`) and a callback returning the current path (for
  /// `go_router`, `() => router.state.uri.path`, returning null while the
  /// configuration is empty).
  void attachRouteListener(
    Listenable listenable,
    String? Function() currentPath,
  ) {
    if (!isAvailable || _routeListenerAttached) return;
    _routeListenerAttached = true;

    void onRouteChanged() {
      final path = currentPath();
      if (path == null) return;
      _lastRoutePath = path;
      syncVisibilityForRoute(path);
    }

    listenable.addListener(onRouteChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => onRouteChanged());
  }

  // ── Modals ─────────────────────────────────────────────────────────────

  /// Hides the bar while a modal is up (reference-counted — safe to nest).
  Future<void> hideForModal() async {
    if (!isAvailable) return;
    _modalHideCount++;
    if (_modalHideCount == 1) {
      await syncVisibility();
    }
  }

  /// Balances [hideForModal]; restores visibility once the last modal
  /// closes — route-appropriate when a [routePolicy] is in use, otherwise
  /// simply shows the bar again.
  Future<void> showAfterModal() async {
    if (!isAvailable) return;
    if (_modalHideCount > 0) _modalHideCount--;
    if (_modalHideCount > 0) return;
    final path = _lastRoutePath;
    if (path != null && routePolicy != null) {
      await syncVisibilityForRoute(path);
    } else {
      await syncVisibility();
    }
  }

  /// Shows a modal bottom sheet above the native tab bar overlay, hiding the
  /// bar for the sheet's lifetime.
  Future<T?> presentModalBottomSheet<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    Color? backgroundColor,
    bool isScrollControlled = false,
    bool useRootNavigator = true,
    bool isDismissible = true,
    bool enableDrag = true,
    ShapeBorder? shape,
  }) async {
    await hideForModal();
    try {
      if (!context.mounted) return null;
      return await showModalBottomSheet<T>(
        context: context,
        builder: builder,
        backgroundColor: backgroundColor,
        isScrollControlled: isScrollControlled,
        useRootNavigator: useRootNavigator,
        isDismissible: isDismissible,
        enableDrag: enableDrag,
        shape: shape,
      );
    } finally {
      await showAfterModal();
    }
  }
}

/// Positions a [FloatingActionButton] above the native iOS tab bar overlay
/// with spacing from [theme].
class LiquidGlassNativeTabShellFabLocation extends FloatingActionButtonLocation {
  const LiquidGlassNativeTabShellFabLocation({
    this.theme = LiquidGlassTheme.defaultTheme,
    this.endMargin = 16,
  });

  final LiquidGlassTheme theme;
  final double endMargin;

  @override
  Offset getOffset(ScaffoldPrelayoutGeometry scaffoldGeometry) {
    final fabSize = scaffoldGeometry.floatingActionButtonSize;
    final x = scaffoldGeometry.scaffoldSize.width - fabSize.width - endMargin;
    final y =
        scaffoldGeometry.scaffoldSize.height -
        fabSize.height -
        scaffoldGeometry.minViewPadding.bottom -
        theme.nativeFabBottomOffset;
    return Offset(x, y);
  }

  @override
  String toString() => 'FloatingActionButtonLocation.liquidGlassNativeTabShell';
}
