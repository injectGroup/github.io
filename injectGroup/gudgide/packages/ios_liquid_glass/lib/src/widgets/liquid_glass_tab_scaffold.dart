import 'dart:async';

import 'package:flutter/material.dart';

import '../models/liquid_glass_native_tab.dart';
import '../models/liquid_glass_nav_item.dart';
import '../models/liquid_glass_tab_destination.dart';
import '../platform/liquid_glass_platform.dart';
import '../theme/liquid_glass_style.dart';
import '../theme/liquid_glass_theme.dart';
import 'liquid_glass_bottom_nav.dart';
import 'liquid_glass_navigator_observer.dart';
import 'native_tab_bar_shell.dart';

class LiquidGlassTabScaffold extends StatefulWidget {
  const LiquidGlassTabScaffold({
    required this.destinations,
    required this.currentIndex,
    required this.onIndexChanged,
    this.theme = LiquidGlassTheme.defaultTheme,
    this.themeBuilder,
    this.style,
    this.barVisible = true,
    this.shouldHideOverlay,
    this.overlayListenable,
    this.preferLiquidFallback = false,
    this.applyContentInset = true,
    super.key,
  })  : nativeTabs = null,
        fallbackItems = null,
        child = null;

  const LiquidGlassTabScaffold.shell({
    required List<LiquidGlassNativeTab> this.nativeTabs,
    required List<LiquidGlassNavItem> this.fallbackItems,
    required Widget this.child,
    required this.currentIndex,
    required this.onIndexChanged,
    this.theme = LiquidGlassTheme.defaultTheme,
    this.themeBuilder,
    this.style,
    this.barVisible = true,
    this.shouldHideOverlay,
    this.overlayListenable,
    this.preferLiquidFallback = false,
    this.applyContentInset = true,
    super.key,
  }) : destinations = null;

  final List<LiquidGlassTabDestination>? destinations;
  final List<LiquidGlassNativeTab>? nativeTabs;
  final List<LiquidGlassNavItem>? fallbackItems;
  final Widget? child;
  final int currentIndex;
  final ValueChanged<int> onIndexChanged;
  final LiquidGlassTheme theme;
  final LiquidGlassTheme Function(BuildContext context)? themeBuilder;
  final LiquidGlassStyle? style;
  final bool barVisible;
  final bool Function()? shouldHideOverlay;
  final Listenable? overlayListenable;
  final bool preferLiquidFallback;
  final bool applyContentInset;

  static double contentBottomClearance(
    BuildContext context, {
    LiquidGlassTheme? theme,
  }) {
    final resolved = theme ?? LiquidGlassTheme.adaptive(context);
    if (LiquidGlassPlatform.supportsNativeTabShell) {
      return resolved.nativeShellBottomInset(context);
    }
    return LiquidGlassBottomNav.contentBottomClearance(
      context,
      theme: resolved,
    );
  }

  static EdgeInsets scrollPadding(BuildContext context) {
    return EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom);
  }

  @override
  State<LiquidGlassTabScaffold> createState() => _LiquidGlassTabScaffoldState();
}

class _LiquidGlassTabScaffoldState extends State<LiquidGlassTabScaffold> {
  final LiquidGlassNativeTabShell _shell = LiquidGlassNativeTabShell.instance;
  int _installedTabCount = 0;
  Brightness? _lastBrightness;
  bool _gateAttached = false;

  bool get _useNativeShell => LiquidGlassPlatform.supportsNativeTabShell;

  LiquidGlassTheme _themeFor(BuildContext context) =>
      widget.themeBuilder?.call(context) ?? widget.theme;

  List<LiquidGlassNativeTab> get _nativeTabs =>
      widget.nativeTabs ??
      widget.destinations!.map((d) => d.toNativeTab()).toList();

  List<LiquidGlassNavItem> get _fallbackItems =>
      widget.fallbackItems ??
      widget.destinations!.map((d) => d.toFallbackItem()).toList();

  bool _shouldHide() {
    if (!mounted) return true;
    final ModalRoute<dynamic>? route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return true;
    return widget.shouldHideOverlay?.call() ?? false;
  }

  @override
  void initState() {
    super.initState();
    if (!_useNativeShell) return;
    _shell.onTabSelected = _onNativeTabSelected;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _attachGate();
      unawaited(_installNativeShell());
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_useNativeShell) return;
    final Brightness brightness = Theme.of(context).brightness;
    if (_lastBrightness != null && _lastBrightness != brightness) {
      unawaited(_syncNativeTabs());
    }
    _lastBrightness = brightness;
    if (_gateAttached) {
      unawaited(_shell.syncVisibility(hostVisible: widget.barVisible));
    }
  }

  @override
  void didUpdateWidget(covariant LiquidGlassTabScaffold oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_useNativeShell) return;

    if (oldWidget.overlayListenable != widget.overlayListenable) {
      _attachGate();
    }

    if (oldWidget.barVisible != widget.barVisible) {
      unawaited(_shell.syncVisibility(hostVisible: widget.barVisible));
    }
    if (oldWidget.currentIndex != widget.currentIndex) {
      unawaited(_shell.setSelectedIndex(widget.currentIndex));
    }
    if (!_sameNativeTabs(oldWidget)) {
      unawaited(_syncNativeTabs());
    }
  }

  @override
  void dispose() {
    if (_useNativeShell) {
      _shell.onTabSelected = null;
      _shell.detachVisibilityGate();
      unawaited(_shell.uninstallShell());
    }
    super.dispose();
  }

  void _attachGate() {
    // Always listen to the package navigator observer (when registered)
    // plus any app-provided listenable (e.g. AutoRoute AppRouter). Router
    // notify often fires *before* ModalRoute.isCurrent flips; the
    // observer + post-frame sync in attachVisibilityGate covers that.
    final List<Listenable> listenables = <Listenable>[
      LiquidGlassNavigatorObserver.instance,
      if (widget.overlayListenable != null) widget.overlayListenable!,
    ];
    _shell.attachVisibilityGate(
      shouldHide: _shouldHide,
      listenable: Listenable.merge(listenables),
    );
    _gateAttached = true;
  }

  void _onNativeTabSelected(int index) {
    final items = _fallbackItems;
    if (index >= 0 && index < items.length) {
      items[index].onTap?.call();
    }
    widget.onIndexChanged(index);
  }

  Future<void> _installNativeShell() async {
    final tabs = _nativeTabs;
    if (tabs.length < 2 || !mounted) return;
    final theme = _themeFor(context);
    await _shell.initialize();
    await _shell.ensureInstalled(tabs, theme: theme);
    _installedTabCount = tabs.length;
    await _shell.setSelectedIndex(widget.currentIndex);
    await _shell.syncVisibility(hostVisible: widget.barVisible);
  }

  Future<void> _syncNativeTabs() async {
    if (!mounted) return;
    final tabs = _nativeTabs;
    final theme = _themeFor(context);
    if (!_shell.isInstalled) {
      await _installNativeShell();
      return;
    }
    if (tabs.length != _installedTabCount) {
      await _shell.uninstallShell();
      _installedTabCount = 0;
      await _installNativeShell();
      return;
    }
    await _shell.configureTabs(tabs, theme: theme);
  }

  bool _sameNativeTabs(LiquidGlassTabScaffold oldWidget) {
    final a = oldWidget.nativeTabs ??
        oldWidget.destinations?.map((d) => d.toNativeTab()).toList();
    final b = _nativeTabs;
    if (a == null || a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].title != b[i].title ||
          a[i].systemImage != b[i].systemImage ||
          a[i].selectedSystemImage != b[i].selectedSystemImage ||
          a[i].badge != b[i].badge) {
        return false;
      }
    }
    return true;
  }

  Widget _body() {
    if (widget.child != null) return widget.child!;
    final destinations = widget.destinations!;
    return IndexedStack(
      index: widget.currentIndex.clamp(0, destinations.length - 1),
      sizing: StackFit.expand,
      children: destinations.map((d) => d.page).toList(),
    );
  }

  Widget _withInset(Widget child, LiquidGlassTheme theme) {
    if (!widget.applyContentInset) return child;
    final mq = MediaQuery.of(context);
    final clearance = LiquidGlassTabScaffold.contentBottomClearance(
      context,
      theme: theme,
    );
    return MediaQuery(
      data: mq.copyWith(
        padding: mq.padding.copyWith(bottom: clearance),
      ),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = _themeFor(context);
    final body = _withInset(_body(), theme);

    if (_useNativeShell) {
      return body;
    }

    final bool routeCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    final bool showFallbackBar = widget.barVisible && routeCurrent;

    return Stack(
      fit: StackFit.expand,
      children: [
        body,
        AnimatedOpacity(
          opacity: showFallbackBar ? 1 : 0,
          duration: const Duration(milliseconds: 200),
          child: IgnorePointer(
            ignoring: !showFallbackBar,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: LiquidGlassBottomNav(
                items: _fallbackItems,
                currentIndex:
                    widget.currentIndex.clamp(0, _fallbackItems.length - 1),
                onIndexChanged: (index) {
                  _fallbackItems[index].onTap?.call();
                  widget.onIndexChanged(index);
                },
                theme: theme,
                style: widget.style,
                preferLiquid: widget.preferLiquidFallback,
                visibility: showFallbackBar,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
