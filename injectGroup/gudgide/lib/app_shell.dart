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
import 'package:gudgide/features/profile/profile_screen.dart';
import 'package:gudgide/features/workspace/workspace_screen.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/services/location_gate.dart';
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

        // Why: keep Gudgide clay AppIcons + brand colors; Liquid Glass is only
        // the bar background (not SF Symbol / native UITabBar replacement).
        final destinations = <NavigationDestination>[
          const NavigationDestination(
            icon: AppIcon(GudgideIcon.navChat, size: 28),
            selectedIcon: AppIcon(GudgideIcon.navChat, size: 30),
            label: 'Chat',
          ),
          const NavigationDestination(
            icon: AppIcon(GudgideIcon.navDiscover, size: 28),
            selectedIcon: AppIcon(GudgideIcon.navDiscover, size: 30),
            label: 'Discover',
          ),
          const NavigationDestination(
            icon: AppIcon(GudgideIcon.navJourney, size: 28),
            selectedIcon: AppIcon(GudgideIcon.navJourney, size: 30),
            label: 'Journey',
          ),
          const NavigationDestination(
            icon: AppIcon(GudgideIcon.navWorkspace, size: 28),
            selectedIcon: AppIcon(GudgideIcon.navWorkspace, size: 30),
            label: 'Workspace',
          ),
          const NavigationDestination(
            icon: AppIcon(GudgideIcon.navProfile, size: 28),
            selectedIcon: AppIcon(GudgideIcon.navProfile, size: 30),
            label: 'Profile',
          ),
          if (session.isAdmin)
            const NavigationDestination(
              icon: AppIcon(GudgideIcon.navAdmin, size: 28),
              selectedIcon: AppIcon(GudgideIcon.navAdmin, size: 30),
              label: 'Admin',
            ),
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
        final scheme = Theme.of(context).colorScheme;

        _maybeOpenDossierDeepLink(context);
        _maybeAutoStartTour();

        return AppNavScope(
          controller: _appNav,
          child: CoachTourScope(
            controller: _coachTour,
            child: Stack(
              children: [
                Scaffold(
                  extendBody: true,
                  body: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 88),
                      child: IndexedStack(
                        index: safeIndex,
                        children: pages,
                      ),
                    ),
                  ),
                  bottomNavigationBar: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                    child: LiquidGlassMaterial(
                      borderRadius: 28,
                      style: const LiquidGlassStyle(
                        nativeInterfaceStyle: LiquidGlassInterfaceStyle.theme,
                      ),
                      child: NavigationBar(
                        key: CoachTourTargets.navBar,
                        backgroundColor: Colors.transparent,
                        surfaceTintColor: Colors.transparent,
                        elevation: 0,
                        shadowColor: Colors.transparent,
                        indicatorColor:
                            GudGideColors.primary.withValues(alpha: 0.16),
                        selectedIndex: safeIndex,
                        onDestinationSelected: (i) =>
                            setState(() => index = i),
                        destinations: destinations,
                        labelTextStyle: WidgetStateProperty.resolveWith(
                          (states) {
                            final selected =
                                states.contains(WidgetState.selected);
                            return TextStyle(
                              fontSize: 12,
                              fontWeight: selected
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              color: selected
                                  ? GudGideColors.primary
                                  : scheme.onSurfaceVariant,
                            );
                          },
                        ),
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
