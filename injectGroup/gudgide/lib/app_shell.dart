import 'package:flutter/material.dart';
import 'package:gudgide/core/app_nav_scope.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/core/theme_controller.dart';
import 'package:gudgide/features/admin/admin_screen.dart';
import 'package:gudgide/features/chat/chat_screen.dart';
import 'package:gudgide/features/coach_marks/coach_tour.dart';
import 'package:gudgide/features/discover/discover_screen.dart';
import 'package:gudgide/features/journey/dossier_viewer_screen.dart';
import 'package:gudgide/features/journey/journey_screen.dart';
import 'package:gudgide/features/launch/ai_launch_screen.dart';
import 'package:gudgide/features/launch/brand_cold_start_screen.dart';
import 'package:gudgide/features/onboarding/onboarding_screen.dart';
import 'package:gudgide/features/notifications/notification_models.dart';
import 'package:gudgide/features/profile/profile_screen.dart';
import 'package:gudgide/features/workspace/workspace_screen.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/services/location_gate.dart';
import 'package:gudgide/services/notification_service.dart';
import 'package:gudgide/services/vpn_risk_client.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:ios_liquid_glass/ios_liquid_glass.dart';

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.session,
    required this.themeController,
    this.locationGate,
    this.vpnRiskClient,
    this.accountAuth,
    this.firebaseReady = false,
  });

  final SessionState session;
  final ThemeController themeController;
  final LocationGateClient? locationGate;
  final VpnRiskClient? vpnRiskClient;
  final AccountAuthClient? accountAuth;

  /// When true, attempt Auth cold-start restore before showing onboarding.
  final bool firebaseReady;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int index = 0;

  /// Session-only: every cold start before onboarding shows the AI launch.
  bool _aiLaunchSeen = false;

  /// False until Auth restore finishes (or is skipped when Firebase is offline).
  bool _authRestoreDone = false;

  /// False until the cold-start hands + wordmark beat finishes.
  bool _brandSplashDone = false;

  /// Why: hung Auth must not trap users on the brand splash forever.
  static const _authRestoreTimeout = Duration(seconds: 8);

  /// Consumed once so `?dossier=` deep links open after onboarding.
  bool _dossierDeepLinkHandled = false;

  late final CoachTourController _coachTour;
  late final AppNavController _appNav;

  @override
  void initState() {
    super.initState();
    void selectTab(int i) {
      if (mounted) setState(() => index = i);
    }

    _coachTour = CoachTourController(
      session: widget.session,
      onSelectTab: selectTab,
      navDestinationCount: () => widget.session.isAdmin ? 6 : 5,
    );
    _appNav = AppNavController(
      session: widget.session,
      themeController: widget.themeController,
      onSelectTab: selectTab,
    );
    // Why: offline / widget tests have no Auth persistence — paint immediately.
    if (!widget.firebaseReady) {
      _authRestoreDone = true;
      return;
    }
    _restoreSignedInSession();
  }

  @override
  void dispose() {
    _coachTour.dispose();
    _appNav.dispose();
    super.dispose();
  }

  void _maybeOpenDossierDeepLink(BuildContext context) {
    if (_dossierDeepLinkHandled || !widget.session.onboardingComplete) return;
    final shareId = Uri.base.queryParameters['dossier']?.trim() ?? '';
    if (shareId.isEmpty) return;
    _dossierDeepLinkHandled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      DossierViewerScreen.openFromShareId(
        context,
        session: widget.session,
        shareId: shareId,
      );
    });
  }

  void _maybeAutoStartTour() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _coachTour.maybeAutoStart();
    });
  }

  Future<void> _restoreSignedInSession() async {
    final auth = widget.accountAuth ?? AuthService();
    try {
      await auth
          .restoreSessionIfSignedIn(widget.session)
          .timeout(_authRestoreTimeout);
    } catch (e, st) {
      // Why: never block first paint on a restore failure — fall through to onboarding.
      debugPrint('Auth session restore failed: $e\n$st');
    }
    if (mounted) setState(() => _authRestoreDone = true);
  }

  void _onBrandSplashComplete() {
    if (!mounted || _brandSplashDone) return;
    setState(() => _brandSplashDone = true);
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        // Why: every cold start keeps a branded surface through auth restore
        // instead of an unbranded spinner; dismiss when both gates pass.
        if (!_authRestoreDone || !_brandSplashDone) {
          return BrandColdStartScreen(
            key: const ValueKey('gudgide-brand-cold-start'),
            onComplete: _onBrandSplashComplete,
          );
        }
        if (!session.onboardingComplete) {
          // Why: sign-out can leave tab index on Profile/Admin; tabs are hidden
          // now, so reset quietly for the next authenticated session.
          index = 0;
          if (!_aiLaunchSeen) {
            return AiLaunchScreen(
              key: const ValueKey('gudgide-ai-launch'),
              onContinue: () => setState(() => _aiLaunchSeen = true),
            );
          }
          return OnboardingScreen(
            key: const ValueKey('gudgide-onboarding'),
            session: session,
            themeController: widget.themeController,
            locationGate: widget.locationGate,
            // Why: VPN check needs Functions; offline/widget runs use a clear fake.
            vpnRiskClient: widget.vpnRiskClient ??
                (widget.firebaseReady ? null : FakeVpnRiskClient()),
            accountAuth: widget.accountAuth,
          );
        }

        // Why: LiquidGlassBottomNav (not Material NavigationBar, not native
        // UITabBar) keeps clay AppIcons, a real glass capsule, and a
        // sliding selection indicator. Prefer native UIGlassEffect over the
        // Impeller morph droplet — that path fades the glass after travel
        // and leaves a near-invisible rest pill (flash-then-gone).
        LiquidGlassNavItem clayTab(
          String label,
          GudgideIcon icon, {
          Widget Function(BuildContext context, LiquidGlassNavGlyph glyph)?
              iconBuilder,
        }) {
          return LiquidGlassNavItem.custom(
            label: label,
            iconBuilder: iconBuilder ??
                (context, glyph) => AppIcon(
                      icon,
                      size: glyph.size,
                    ),
          );
        }

        final navItems = <LiquidGlassNavItem>[
          clayTab('Chat', GudgideIcon.navChat),
          clayTab('Discover', GudgideIcon.navDiscover),
          clayTab('Journey', GudgideIcon.navJourney),
          clayTab('Workspace', GudgideIcon.navWorkspace),
          // Why: unread badge on Profile so members see alerts on any tab.
          clayTab(
            'Profile',
            GudgideIcon.navProfile,
            iconBuilder: (context, glyph) {
              return StreamBuilder<NotificationMeta>(
                stream: NotificationService().watchMeta(),
                builder: (context, snap) {
                  final unread = snap.data?.unreadCount ?? 0;
                  return Badge(
                    isLabelVisible: unread > 0,
                    label: Text(
                      unread > 99 ? '99+' : '$unread',
                      style: const TextStyle(fontSize: 10),
                    ),
                    child: AppIcon(
                      GudgideIcon.navProfile,
                      size: glyph.size,
                    ),
                  );
                },
              );
            },
          ),
          if (session.isAdmin) clayTab('Admin', GudgideIcon.navAdmin),
        ];

        final pages = <Widget>[
          ChatScreen(session: session),
          DiscoverScreen(session: session),
          JourneyScreen(
            session: session,
            themeController: widget.themeController,
          ),
          WorkspaceScreen(session: session),
          ProfileScreen(
            session: session,
            themeController: widget.themeController,
          ),
          if (session.isAdmin) AdminScreen(session: session),
        ];

        final safeIndex = index.clamp(0, pages.length - 1);
        // Why: native/plain BottomNavShell adds MediaQuery.padding.bottom on
        // top of barOuterPaddingBottom. Full home-indicator padding left a
        // dead band under the capsule; keep a tight gap instead.
        final homeIndicator = MediaQuery.viewPaddingOf(context).bottom;
        final barBottomGap = homeIndicator > 0 ? 10.0 : 12.0;
        final glassTheme = LiquidGlassTheme.of(context).copyWith(
          activeColor: GudGideColors.primary,
          inactiveColor: Theme.of(context).colorScheme.onSurfaceVariant,
          labelFontSize: 10,
          iconSize: 26,
          // Why: Material NavigationBar was taller than the icons; keep the
          // glass capsule tight to the icon + label cluster.
          barHeight: 64,
          liquidBarContentHeight: 52,
          activeIndicatorHeight: 48,
          barOuterPaddingBottom: barBottomGap,
          barOuterPaddingTop: 0,
          // Why: native sliding pill must read clearly on the frosted
          // capsule at rest (defaults were too faint on light glass).
          activeIndicatorFillStartOpacity: 0.14,
          activeIndicatorFillMidOpacity: 0.55,
          activeIndicatorFillEndOpacity: 0.32,
          activeIndicatorShadowOpacity: 0.28,
        );
        // Why: native capsule has no Impeller droplet grow — clearance is
        // bar height + intentional bottom gap (+ small shadow buffer).
        final bottomClearance = glassTheme.barHeight + barBottomGap + 8;

        _maybeOpenDossierDeepLink(context);
        _maybeAutoStartTour();

        return AppNavScope(
          controller: _appNav,
          child: CoachTourScope(
            controller: _coachTour,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Scaffold(
                  extendBody: true,
                  // Why: inject clearance then SafeArea(bottom) so Chat
                  // composers and every tab body clear the floating pill —
                  // MediaQuery alone is ignored by Column layouts.
                  body: MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      padding: MediaQuery.of(context).padding.copyWith(
                            bottom: bottomClearance,
                          ),
                    ),
                    child: SafeArea(
                      child: IndexedStack(
                        index: safeIndex,
                        children: pages,
                      ),
                    ),
                  ),
                ),
                // Why: zero bottom padding so BottomNavShell SafeArea does
                // not stack the full home-indicator inset again. Align pins
                // the native/plain capsule (not a full-screen Impeller overlay).
                Align(
                  alignment: Alignment.bottomCenter,
                  child: MediaQuery(
                    data: MediaQuery.of(context).removePadding(
                      removeBottom: true,
                    ),
                    child: KeyedSubtree(
                      key: CoachTourTargets.navBar,
                      child: LiquidGlassBottomNav(
                        items: navItems,
                        currentIndex: safeIndex,
                        onIndexChanged: (i) => setState(() => index = i),
                        theme: glassTheme,
                        style: const LiquidGlassStyle(
                          nativeInterfaceStyle:
                              LiquidGlassInterfaceStyle.theme,
                        ),
                        // Why: Impeller morph glass fades after travel; native
                        // keeps BottomNavActiveIndicator visible and sliding.
                        preferLiquid: false,
                        hideLabels: false,
                      ),
                    ),
                  ),
                ),
                ListenableBuilder(
                  listenable: _coachTour,
                  builder: (context, _) =>
                      CoachTourOverlay(controller: _coachTour),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
