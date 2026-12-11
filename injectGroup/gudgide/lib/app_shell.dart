import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/adaptive/adaptive.dart';
import 'package:gudgide/core/app_haptics.dart';
import 'package:gudgide/core/app_nav_scope.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/notification_sounds.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/core/theme_controller.dart';
import 'package:gudgide/services/device_os_notifications.dart';
import 'package:gudgide/services/fcm_push_service.dart';
import 'package:gudgide/features/admin/admin_screen.dart';
import 'package:gudgide/features/chat/chat_screen.dart';
import 'package:gudgide/features/coach_marks/coach_tour.dart';
import 'package:gudgide/features/discover/discover_screen.dart';
import 'package:gudgide/features/journey/dossier_viewer_screen.dart';
import 'package:gudgide/features/journey/journey_screen.dart';
import 'package:gudgide/features/launch/ai_launch_screen.dart';
import 'package:gudgide/features/launch/brand_cold_start_screen.dart';
import 'package:gudgide/features/onboarding/onboarding_screen.dart';
import 'package:gudgide/features/journey/journey_plan_access.dart';
import 'package:gudgide/features/notifications/inbox_unread_strip.dart';
import 'package:gudgide/features/notifications/notification_models.dart';
import 'package:gudgide/features/notifications/notification_open.dart';
import 'package:gudgide/features/notifications/reminder_alarm_screen.dart';
import 'package:gudgide/features/notifications/reminder_alarm_watch.dart';
import 'package:gudgide/features/profile/profile_screen.dart';
import 'package:gudgide/features/workspace/workspace_screen.dart';
import 'package:gudgide/services/admin_notification_service.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/services/chat_unread_service.dart';
import 'package:gudgide/services/community_chat_service.dart';
import 'package:gudgide/services/device_reminder_cleanup.dart';
import 'package:gudgide/services/journey_service.dart';
import 'package:gudgide/services/location_gate.dart';
import 'package:gudgide/services/native_reminder_alarm.dart';
import 'package:gudgide/services/notification_service.dart';
import 'package:gudgide/services/notification_sound_service.dart';
import 'package:gudgide/services/rag_client.dart';
import 'package:gudgide/services/shell_tab_store.dart';
import 'package:gudgide/services/vpn_risk_client.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/gudgide_liquid_bottom_nav.dart';
import 'package:ios_liquid_glass/ios_liquid_glass.dart';

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.session,
    required this.themeController,
    this.locationGate,
    this.vpnRiskClient,
    this.accountAuth,
    this.ragClient,
    this.firebaseReady = false,
  });

  final SessionState session;
  final ThemeController themeController;
  final LocationGateClient? locationGate;
  final VpnRiskClient? vpnRiskClient;
  final AccountAuthClient? accountAuth;

  /// Scripted guide for widget tests; production uses the default [RagClient].
  final RagClient? ragClient;

  /// When true, attempt Auth cold-start restore before showing onboarding.
  final bool firebaseReady;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int index = 0;

  final ChatUnreadService _chatUnread = ChatUnreadService();
  final NotificationService _notificationService = NotificationService();
  Stream<Map<String, int>>? _chatUnreadStream;
  Corridor? _chatUnreadCorridor;
  bool? _chatUnreadPlus;
  Stream<int>? _inboxUnreadStream;
  int? _lastInboxUnread;
  int? _lastChatUnread;
  int _cachedInboxUnread = 0;
  int _cachedChatUnread = 0;
  bool _chatUnreadReady = false;
  bool _inboxUnreadReady = false;
  bool _osNotificationsPrimed = false;
  bool _consumingNotificationLaunch = false;
  bool _consumingReminderAlarm = false;

  /// Drop cached unread watches when the member loses community chat access.
  void _clearChatUnreadWatch() {
    _chatUnreadStream = null;
    _chatUnreadCorridor = null;
    _chatUnreadPlus = null;
    _lastChatUnread = null;
    _chatUnreadReady = false;
  }

  /// Stable stream so StreamBuilder does not re-baseline on every rebuild.
  Stream<Map<String, int>> _watchChatUnreadByRoom({
    required Corridor corridor,
    required bool isPlus,
  }) {
    if (_chatUnreadStream != null &&
        _chatUnreadCorridor == corridor &&
        _chatUnreadPlus == isPlus) {
      return _chatUnreadStream!;
    }
    _chatUnreadCorridor = corridor;
    _chatUnreadPlus = isPlus;
    _chatUnreadStream = _chatUnread.watchUnreadByRoom(
      corridor: corridor,
      isPlus: isPlus,
    );
    return _chatUnreadStream!;
  }

  /// Stable inbox unread stream — a new `NotificationService()` per rebuild
  /// resubscribes and briefly emits null→0, which wiped OS banners + badge.
  Stream<int> _watchInboxUnreadCount() {
    return _inboxUnreadStream ??= _notificationService.watchUnreadCount();
  }

  /// Session-only: every cold start before onboarding shows the AI launch.
  bool _aiLaunchSeen = false;

  /// Set when the welcome's Log in button was tapped; onboarding then opens on
  /// the email prompt instead of the sign-up steps.
  bool _logInFromLaunch = false;

  /// Why: sign-out flips `onboardingComplete` off while `_aiLaunchSeen` stays
  /// true; without this flag we would skip landing and drop into sign-in.
  bool _hadCompletedOnboarding = false;

  /// False until Auth restore finishes (or is skipped when Firebase is offline).
  bool _authRestoreDone = false;

  /// False until the cold-start hands + wordmark beat finishes.
  bool _brandSplashDone = false;

  /// Why: hung Auth must not trap users on the brand splash forever.
  static const _authRestoreTimeout = Duration(seconds: 8);

  /// Why: keep the brand beat over an empty shell when Firestore is slow,
  /// but never trap returning members if journey seed hangs.
  static const _contentReadyTimeout = Duration(seconds: 6);

  /// Consumed once so `?dossier=` deep links open after onboarding.
  bool _dossierDeepLinkHandled = false;

  late final CoachTourController _coachTour;
  late final AppNavController _appNav;

  @override
  void initState() {
    super.initState();
    void selectTab(int i) => _selectShellTab(i);

    _coachTour = CoachTourController(
      session: widget.session,
      onSelectTab: selectTab,
      navDestinationCount: () => widget.session.isAdmin ? 6 : 5,
      onFinished: _onCoachTourFinished,
    );
    _appNav = AppNavController(
      session: widget.session,
      themeController: widget.themeController,
      onSelectTab: selectTab,
    );
    NotificationLaunch.pending.addListener(_onNotificationLaunchRequested);
    ReminderAlarmLaunch.pending.addListener(_onReminderAlarmRequested);
    // Why: offline / widget tests have no Auth persistence — paint after the
    // brand beat only. Content-ready seeding needs Firebase (see restore path).
    if (!widget.firebaseReady) {
      _authRestoreDone = true;
      unawaited(_restoreLastShellTab());
      return;
    }
    unawaited(_restoreSignedInSession());
  }

  /// Seed journey before leaving BrandColdStart so the first shell paint is
  /// not an empty spinner. Photo hydrate stays in AuthService's background path.
  Future<void> _awaitPrimaryShellContent() async {
    if (widget.session.journey != null) {
      unawaited(JourneyService().reconcileScheduledNotices(widget.session));
      return;
    }
    try {
      await JourneyService()
          .ensureSeeded(widget.session)
          .timeout(_contentReadyTimeout);
      unawaited(JourneyService().reconcileScheduledNotices(widget.session));
    } catch (e, st) {
      // Why: timeout / offline must still dismiss splash; tabs keep their own
      // loading / error UI rather than trapping on the brand beat.
      debugPrint('shell_content_ready_failed: $e\n$st');
    }
  }

  /// Persist tab changes so cold start reopens where the member left.
  void _selectShellTab(int i) {
    if (!mounted) return;
    setState(() => index = i);
    if (widget.session.onboardingComplete) {
      unawaited(ShellTabStore.save(i));
    }
  }

  Future<void> _restoreLastShellTab() async {
    if (!widget.session.onboardingComplete) return;
    final saved = await ShellTabStore.load();
    if (!mounted || !widget.session.onboardingComplete) return;
    final max = widget.session.isAdmin ? 5 : 4;
    final next = saved.clamp(0, max);
    if (next != index) setState(() => index = next);
  }

  @override
  void dispose() {
    NotificationLaunch.pending.removeListener(_onNotificationLaunchRequested);
    ReminderAlarmLaunch.pending.removeListener(_onReminderAlarmRequested);
    _coachTour.dispose();
    _appNav.dispose();
    DeviceOsNotifications.instance.dispose();
    super.dispose();
  }

  void _onNotificationLaunchRequested() {
    if (!mounted || !widget.session.onboardingComplete) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_consumeNotificationLaunch());
    });
  }

  void _onReminderAlarmRequested() {
    if (!mounted || !widget.session.onboardingComplete) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_consumeReminderAlarm());
    });
  }

  /// First-run guide must win over leftover AlarmKit / calendar opens.
  bool get _blockReminderLaunchesForFirstRunGuide =>
      !widget.session.shellTourComplete || _coachTour.isActive;

  void _onCoachTourFinished() {
    if (!mounted || !widget.session.needsRegistration) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(openAppNavTarget(context, 'profile.completion'));
    });
  }

  /// OS shade / cold-start tap → exact deep link (and chat message when set).
  Future<void> _consumeNotificationLaunch() async {
    if (_consumingNotificationLaunch || !mounted) return;
    if (!widget.session.onboardingComplete) return;
    if (_blockReminderLaunchesForFirstRunGuide) {
      discardPendingReminderLaunches();
      return;
    }
    final target = NotificationLaunch.take();
    if (target == null) return;
    _consumingNotificationLaunch = true;
    try {
      // Why: Island / soft calendar opens must not skip the swipe alarm when a
      // Workspace reminder is overdue — promote before navigating calendar.
      final link = target.deepLink?.trim() ?? '';
      if (link == 'workspace.calendar' &&
          ReminderAlarmWatch.instance.promoteToAlarmIfOverdue(target)) {
        if (mounted) unawaited(_consumeReminderAlarm());
        return;
      }
      final notifId = target.notificationId?.trim();
      if (notifId != null && notifId.isNotEmpty) {
        try {
          await NotificationService().markRead(notifId);
        } catch (_) {
          // Still open the destination if mark-read fails.
        }
      }
      if (!mounted) return;
      await openNotificationDestination(context, target);
    } finally {
      _consumingNotificationLaunch = false;
    }
  }

  /// Full-screen alarm → swipe-to-open → deep link (stops ring/vibe first).
  Future<void> _consumeReminderAlarm() async {
    if (_consumingReminderAlarm || !mounted) return;
    if (!widget.session.onboardingComplete) return;
    if (_blockReminderLaunchesForFirstRunGuide) {
      discardPendingReminderLaunches();
      ReminderAlarmWatch.instance.clear();
      unawaited(NativeReminderAlarm.instance.stopActive());
      return;
    }
    final target = ReminderAlarmLaunch.take();
    if (target == null) return;
    _consumingReminderAlarm = true;
    ReminderAlarmLaunch.presenting = true;
    try {
      final session = widget.session;
      // Why: calendar full-screen ring uses the Settings alarm tone (default Beacon).
      final tone = GudgideNotificationSound.fromId(
        session.profile.alarmNotificationSoundId,
        fallback: GudgideNotificationSound.alarmDefault,
      );
      if (!mounted) return;
      await showGeneralDialog<void>(
        context: context,
        barrierDismissible: false,
        barrierColor: GudGideColors.secondaryBackground,
        useRootNavigator: true,
        pageBuilder: (dialogContext, animation, secondaryAnimation) {
          // Why: ReminderAlarmScreen starts Flutter audio then stopActive —
          // do not stop Island here (silent gap / race with Open handoff).
          return ReminderAlarmScreen(
            target: target,
            tone: tone,
            vibrationEnabled: session.profile.notificationVibrationEnabled,
            onOpened: () async {
              ReminderAlarmWatch.instance.acknowledge(target);
              Navigator.of(dialogContext, rootNavigator: true).pop();
              if (!mounted) return;
              await openNotificationDestination(context, target);
            },
          );
        },
      );
    } finally {
      ReminderAlarmLaunch.presenting = false;
      _consumingReminderAlarm = false;
      // Why: a second due reminder may have queued while the first was open.
      if (mounted && ReminderAlarmLaunch.pending.value != null) {
        unawaited(_consumeReminderAlarm());
      }
    }
  }

  Future<AppNotification?> _latestUnreadInbox() async {
    try {
      final items = await NotificationService().loadInboxOnce(limit: 8);
      for (final item in items) {
        if (item.isUnread) return item;
      }
    } catch (_) {
      // Banner can still show a generic count.
    }
    return null;
  }

  /// OS inbox banner carries the newest unread so a tap opens that alert.
  Future<void> _postInboxOsBump({
    required int unreadCount,
    required bool onProfileTab,
  }) async {
    if (!mounted) return;
    final session = widget.session;
    _syncHapticsFromProfile();
    AppHaptics.medium();
    NotificationSoundService().playSystem(
      soundId: session.profile.systemNotificationSoundId,
    );
    final latest = await _latestUnreadInbox();
    if (!mounted) return;
    final openTarget = latest == null
        ? const NotificationOpenTarget(deepLink: 'profile.notifications')
        : NotificationOpenTarget.fromAppNotification(latest);
    await DeviceOsNotifications.instance.onInboxUnreadBump(
      unreadCount: unreadCount,
      badgeTotal: _badgeTotal,
      notificationsEnabled: session.profile.notificationsEnabled,
      vibrationEnabled: session.profile.notificationVibrationEnabled,
      messageSoundId: session.profile.messageNotificationSoundId,
      systemSoundId: session.profile.systemNotificationSoundId,
      onProfileTab: onProfileTab,
      title: latest?.title,
      body: latest?.body,
      personStyle: latest?.isPersonAlert ?? false,
      personName: latest?.actorDisplayName ?? latest?.title,
      personKey: latest?.actorUid,
      personPhotoUrl: latest?.actorPhotoUrl,
      openTarget: openTarget,
    );
  }

  int get _badgeTotal => _cachedInboxUnread + _cachedChatUnread;

  void _syncHapticsFromProfile() {
    AppHaptics.enabled = widget.session.profile.notificationVibrationEnabled;
  }

  /// Icon badge + native NC rows count down when unread drops (not only bumps).
  Future<void> _reconcileOsUnreadTotals() async {
    if (!mounted) return;
    final session = widget.session;
    await DeviceOsNotifications.instance.reconcileUnreadTotals(
      chatUnread: _cachedChatUnread,
      inboxUnread: _cachedInboxUnread,
      notificationsEnabled: session.profile.notificationsEnabled,
      vibrationEnabled: session.profile.notificationVibrationEnabled,
      messageSoundId: session.profile.messageNotificationSoundId,
      systemSoundId: session.profile.systemNotificationSoundId,
    );
  }

  /// After both unread watches have real data, force badge = inbox + chat.
  void _maybeSyncBadgeAfterBothReady() {
    if (!_chatUnreadReady || !_inboxUnreadReady) return;
    if (!widget.session.profile.notificationsEnabled) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_reconcileOsUnreadTotals());
    });
  }

  Future<void> _primeOsNotifications() async {
    if (_osNotificationsPrimed || !widget.firebaseReady) return;
    if (!widget.session.onboardingComplete) return;
    if (!widget.session.profile.notificationsEnabled) return;
    _osNotificationsPrimed = true;
    _syncHapticsFromProfile();
    await DeviceOsNotifications.instance.ensureInitialized(
      messageTone: GudgideNotificationSound.fromId(
        widget.session.profile.messageNotificationSoundId,
        fallback: GudgideNotificationSound.messageDefault,
      ),
      systemTone: GudgideNotificationSound.fromId(
        widget.session.profile.systemNotificationSoundId,
        fallback: GudgideNotificationSound.systemDefault,
      ),
      vibrationEnabled: widget.session.profile.notificationVibrationEnabled,
    );
    // Why: MethodChannel is live after init — push inbox+chat total even if
    // the unread streams already emitted before the channel was ready.
    if (_chatUnreadReady && _inboxUnreadReady) {
      await _reconcileOsUnreadTotals();
    }
    // Why: FCM token must be registered while signed in so Functions can push
    // APNs banners when this process is force-quit.
    final fcm = FcmPushService();
    await fcm.start();
    await fcm.consumeInitialMessage();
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
      // Why: never block first paint on a restore failure. A signed-in user is
      // already marked onboarded before the profile read, so only a visitor
      // with no Auth session falls through to onboarding.
      debugPrint('Auth session restore failed: $e\n$st');
      // Why: Future.timeout aborts before AuthService's catch — recover so a
      // verified persisted Auth user is not stranded on AiLaunchScreen.
      try {
        await auth.recoverShellAfterRestoreTimeout(widget.session);
      } catch (recoverError, recoverSt) {
        debugPrint(
          'Auth shell recover failed: $recoverError\n$recoverSt',
        );
      }
    }
    if (!mounted) return;
    if (widget.session.onboardingComplete) {
      // Why: light Auth restore marks onboarded before journey seed; hold the
      // brand splash until primary content is ready so members never land on
      // an empty shell after the hands beat.
      await _awaitPrimaryShellContent();
      if (!mounted) return;
      final saved = await ShellTabStore.load();
      if (!mounted) return;
      final max = widget.session.isAdmin ? 5 : 4;
      index = saved.clamp(0, max);
    }
    setState(() => _authRestoreDone = true);
    // Why: hot restart can deliver Auth after the first wait returned null —
    // keep retrying briefly so finished members are not stranded on AiLaunch.
    if (!widget.session.onboardingComplete) {
      unawaited(_retryRestoreAfterLateAuth(auth));
    }
  }

  /// Second-chance Auth restore when the first cold-start wait saw no user.
  Future<void> _retryRestoreAfterLateAuth(AccountAuthClient auth) async {
    for (var attempt = 0; attempt < 6; attempt++) {
      await Future<void>.delayed(const Duration(milliseconds: 400));
      if (!mounted || widget.session.onboardingComplete) return;
      try {
        await auth.restoreSessionIfSignedIn(widget.session);
      } catch (e, st) {
        debugPrint('late_auth_restore_failed: $e\n$st');
      }
      if (!mounted) return;
      if (!widget.session.onboardingComplete) {
        try {
          await auth.recoverShellAfterRestoreTimeout(widget.session);
        } catch (e, st) {
          debugPrint('late_auth_recover_failed: $e\n$st');
        }
      }
      if (!mounted || !widget.session.onboardingComplete) continue;
      await _awaitPrimaryShellContent();
      if (!mounted) return;
      final saved = await ShellTabStore.load();
      if (!mounted) return;
      final max = widget.session.isAdmin ? 5 : 4;
      setState(() {
        index = saved.clamp(0, max);
      });
      return;
    }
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
        if (session.onboardingComplete && !session.loginOtpPending) {
          _hadCompletedOnboarding = true;
          _syncHapticsFromProfile();
          unawaited(_primeOsNotifications());
        } else if (_hadCompletedOnboarding &&
            !session.onboardingComplete &&
            !session.loginOtpPending) {
          // Why: return to the branded landing after sign-out, not straight
          // into OnboardingScreen (which auto-opens sign-in for remembered
          // accounts). Explicit Log in on landing still sets `_logInFromLaunch`.
          // Login Email OTP keeps onboardingComplete true and uses
          // loginOtpPending only — do not treat that as sign-out.
          _aiLaunchSeen = false;
          _logInFromLaunch = false;
          _hadCompletedOnboarding = false;
        }

        // Why: Email OTP is session-only; keep the onboarding composer visible
        // without flipping durable onboardingComplete (wipe / re-intake bug).
        final holdForLoginOtp = session.loginOtpPending;
        if (!session.onboardingComplete || holdForLoginOtp) {
          // Why: sign-out can leave tab index on Profile/Admin; tabs are hidden
          // now, so reset quietly for the next authenticated session.
          if (!holdForLoginOtp) index = 0;
          if (!_aiLaunchSeen && !holdForLoginOtp) {
            return AiLaunchScreen(
              key: const ValueKey('gudgide-ai-launch'),
              onContinue: () => setState(() => _aiLaunchSeen = true),
              onLogIn: () => setState(() {
                _aiLaunchSeen = true;
                _logInFromLaunch = true;
              }),
            );
          }
          return OnboardingScreen(
            key: const ValueKey('gudgide-onboarding'),
            session: session,
            themeController: widget.themeController,
            // Why: loginOtpPending must resume the code step — never force
            // startInSignIn (that remounts as “what email?” and drops OTP).
            startInSignIn: _logInFromLaunch && !holdForLoginOtp,
            locationGate: widget.locationGate,
            // Why: VPN check needs Functions; offline/widget runs use a clear fake.
            vpnRiskClient: widget.vpnRiskClient ??
                (widget.firebaseReady ? null : FakeVpnRiskClient()),
            accountAuth: widget.accountAuth,
            ragClient: widget.ragClient,
          );
        }

        // Why: Impeller jelly morph refracts under-lens icons; OverlayPortal
        // paints a sharp copy on top (magnification 1.0 so nothing peeks).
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

        // Why: Free + Plus both watch Lounge + Journey room docs for badges;
        // Free still cannot open community transcripts (Plus notice).
        final chatPlus = canAccessJourneyChatRooms(
          session.profile,
          roles: session.roles.toList(),
        );
        // Why: Admin Alerts bell is staff/super only — partners skip shell badge.
        final staffSeesAdminAlerts = session.roles.contains('superAdmin') ||
            session.roles.contains('staff');
        final navItems = <LiquidGlassNavItem>[
          // Why: room activity badges Chat — not the Profile notification inbox.
          clayTab(
            'Chat',
            GudgideIcon.navChat,
            iconBuilder: (context, glyph) {
              // Why: below account-ready cannot read chatRooms — opening unread
              // watches only yields permission-denied noise + Uncaught Error on web.
              if (!session.canUsePrivateAi) {
                if (_chatUnreadStream != null) _clearChatUnreadWatch();
                // Why: still mark chat side ready at 0 so first-load badge
                // can become inbox+0 once the inbox watch emits.
                if (!_chatUnreadReady) {
                  _chatUnreadReady = true;
                  _cachedChatUnread = 0;
                  _lastChatUnread ??= 0;
                  _maybeSyncBadgeAfterBothReady();
                }
                return AppIcon(
                  GudgideIcon.navChat,
                  size: glyph.size,
                );
              }
              return StreamBuilder<Map<String, int>>(
                stream: _watchChatUnreadByRoom(
                  corridor: session.corridor,
                  isPlus: chatPlus,
                ),
                builder: (context, snap) {
                  // Why: ignore waiting frames — a null/missing event must not
                  // be treated as 0 unread (that cleared OS banners + badge).
                  // No initialData here: a fake {} would look like 0→N and
                  // fire a spurious chat OS banner on first real snapshot.
                  if (!snap.hasData && !snap.hasError) {
                    final unread = index == 0 ? 0 : _cachedChatUnread;
                    return Badge(
                      isLabelVisible: unread > 0,
                      label: Text(
                        unread > 99 ? '99+' : '$unread',
                        style: const TextStyle(fontSize: 10),
                      ),
                      child: AppIcon(
                        GudgideIcon.navChat,
                        size: glyph.size,
                      ),
                    );
                  }
                  // Why: while Chat is open, unread lives on the room dropdown
                  // — the nav badge is only for "you're elsewhere".
                  final byRoom = snap.data ?? const <String, int>{};
                  // Why: shell + OS badge only count rooms the member can open.
                  // Free teaser unread on Plus-locked tiles stays in the picker
                  // — counting it here stuck Chat + app icon at 1 forever.
                  final messagesUnread = actionableChatUnreadTotal(
                    byRoom: byRoom,
                    isPlus: chatPlus,
                    corridor: corridorCode(session.corridor),
                  );
                  final unreadRoomId = primaryActionableUnreadRoomId(
                    byRoom: byRoom,
                    isPlus: chatPlus,
                    corridor: corridorCode(session.corridor),
                  );
                  final previous = _lastChatUnread;
                  final firstChatReady = !_chatUnreadReady;
                  _chatUnreadReady = true;
                  _cachedChatUnread = messagesUnread;
                  if (previous != messagesUnread) {
                    _lastChatUnread = messagesUnread;
                    // Why: ChatScreen only hears the live tail of the open
                    // room — shell plays the message tone when any accessible
                    // room goes unread while the member is on another tab.
                    // First snapshot (previous == null) must still sync the
                    // launcher badge — otherwise cold start keeps a stale
                    // icon count until the next delta.
                    if (previous != null &&
                        messagesUnread > previous &&
                        session.profile.notificationsEnabled) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        _syncHapticsFromProfile();
                        AppHaptics.light();
                        NotificationSoundService().playMessage(
                          soundId:
                              session.profile.messageNotificationSoundId,
                        );
                        unawaited(
                          DeviceOsNotifications.instance.onChatUnreadBump(
                            unreadCount: messagesUnread,
                            badgeTotal: _badgeTotal,
                            notificationsEnabled:
                                session.profile.notificationsEnabled,
                            vibrationEnabled:
                                session.profile.notificationVibrationEnabled,
                            messageSoundId:
                                session.profile.messageNotificationSoundId,
                            systemSoundId:
                                session.profile.systemNotificationSoundId,
                            onChatTab: index == 0,
                            // Why: open the unread room, not whatever Chat
                            // was last showing.
                            openTarget: NotificationOpenTarget(
                              deepLink: 'chat.home',
                              roomId: unreadRoomId,
                            ),
                          ),
                        );
                      });
                    } else {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        unawaited(_reconcileOsUnreadTotals());
                      });
                    }
                  } else if (firstChatReady) {
                    _maybeSyncBadgeAfterBothReady();
                  }
                  final unread = index == 0 ? 0 : messagesUnread;
                  return Badge(
                    isLabelVisible: unread > 0,
                    label: Text(
                      unread > 99 ? '99+' : '$unread',
                      style: const TextStyle(fontSize: 10),
                    ),
                    child: AppIcon(
                      GudgideIcon.navChat,
                      size: glyph.size,
                    ),
                  );
                },
              );
            },
          ),
          clayTab('Discover', GudgideIcon.navDiscover),
          clayTab('Journey', GudgideIcon.navJourney),
          clayTab('Workspace', GudgideIcon.navWorkspace),
          // Why: inbox unread lives on the gold strip — Profile tab stays clean.
          clayTab(
            'Profile',
            GudgideIcon.navProfile,
            iconBuilder: (context, glyph) {
              return StreamBuilder<int>(
                stream: _watchInboxUnreadCount(),
                builder: (context, snap) {
                  // Why: waiting/null must not look like 0 unread — that path
                  // called clearInboxOsAlerts and killed mention banners.
                  // No initialData: a fake 0 would look like 0→N and fire a
                  // spurious inbox OS banner on first real snapshot.
                  if (!snap.hasData && !snap.hasError) {
                    return AppIcon(
                      GudgideIcon.navProfile,
                      size: glyph.size,
                    );
                  }
                  final unread = snap.data ?? 0;
                  final previous = _lastInboxUnread;
                  final firstInboxReady = !_inboxUnreadReady;
                  _inboxUnreadReady = true;
                  _cachedInboxUnread = unread;
                  if (previous != unread) {
                    _lastInboxUnread = unread;
                    // Why: schedule outside build — StreamBuilder rebuilds are
                    // not a safe place to start audio / OS alerts. First unread
                    // snapshot must sync the icon badge too (same as chat).
                    if (previous != null &&
                        unread > previous &&
                        session.profile.notificationsEnabled) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        unawaited(_postInboxOsBump(
                          unreadCount: unread,
                          onProfileTab: index == 4,
                        ));
                      });
                    } else {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        unawaited(_reconcileOsUnreadTotals());
                      });
                    }
                  } else if (firstInboxReady) {
                    _maybeSyncBadgeAfterBothReady();
                  }
                  return AppIcon(
                    GudgideIcon.navProfile,
                    size: glyph.size,
                  );
                },
              );
            },
          ),
          // Why: unread Admin Alerts on the tab so staff see them outside Admin.
          if (session.isAdmin)
            clayTab(
              'Admin',
              GudgideIcon.navAdmin,
              iconBuilder: staffSeesAdminAlerts
                  ? (context, glyph) {
                      return StreamBuilder<int>(
                        stream:
                            AdminNotificationService().watchUnreadCount(),
                        builder: (context, snap) {
                          final unread =
                              snap.hasError ? 0 : (snap.data ?? 0);
                          return Badge(
                            isLabelVisible: unread > 0,
                            label: Text(
                              unread > 99 ? '99+' : '$unread',
                              style: const TextStyle(fontSize: 10),
                            ),
                            child: AppIcon(
                              GudgideIcon.navAdmin,
                              size: glyph.size,
                            ),
                          );
                        },
                      );
                    }
                  : null,
            ),
        ];

        final pageCount = session.isAdmin ? 6 : 5;
        final safeIndex = index.clamp(0, pageCount - 1);
        final pages = <Widget>[
          ChatScreen(
            session: session,
            tabActive: safeIndex == 0,
          ),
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
        // Why: Impeller nav would add MediaQuery.padding.bottom on top of
        // barOuterPaddingBottom; we zero padding for the overlay and keep a
        // tight intentional gap instead of the full home-indicator band.
        final homeIndicator = MediaQuery.viewPaddingOf(context).bottom;
        const pillGrowHeight = 22.0;
        final barBottomGap = homeIndicator > 0 ? 10.0 : 12.0;
        final schemeForNav = Theme.of(context).colorScheme;
        final glassTheme = LiquidGlassTheme.of(context).copyWith(
          // Why: scheme.primary is goldBright in dark — light brown primary
          // washes out on darkSurface glass (selected tab looked “missing”).
          activeColor: schemeForNav.primary,
          inactiveColor: schemeForNav.onSurfaceVariant,
          labelFontSize: 10,
          iconSize: 26,
          // Why: Material NavigationBar was taller than the icons; keep the
          // glass capsule tight to the icon + label cluster.
          barHeight: 64,
          liquidBarContentHeight: 52,
          activeIndicatorHeight: 48,
          barOuterPaddingBottom: barBottomGap,
          barOuterPaddingTop: 0,
        );
        // Why: match painted liquid capsule (gap + bar + droplet grow).
        // Safe-area is already folded into barBottomGap via removePadding.
        final bottomClearance =
            glassTheme.barHeight + pillGrowHeight + barBottomGap;
        // Why: with the keyboard up the floating nav is hidden behind it, so
        // keeping its clearance would leave a dead band between the keyboard
        // and every text field. Drop the clearance and fade the nav instead.
        final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
        // Why: Duo inner / foldables / dual-screen need side chrome; system
        // will not verticalize our custom liquid bottom nav.
        final adaptive = AdaptiveWindow.of(context);
        final useRail = adaptive.useNavigationRail;

        _maybeOpenDossierDeepLink(context);
        _maybeAutoStartTour();
        // Why: OS tap may have arrived before onboarding finished painting.
        // First-run tour discards leftovers so Calendar does not steal focus.
        if (_blockReminderLaunchesForFirstRunGuide) {
          if (ReminderAlarmLaunch.pending.value != null ||
              NotificationLaunch.pending.value != null) {
            discardPendingReminderLaunches();
            ReminderAlarmWatch.instance.clear();
            unawaited(NativeReminderAlarm.instance.stopActive());
          }
        } else if (ReminderAlarmLaunch.pending.value != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) unawaited(_consumeReminderAlarm());
          });
        } else if (NotificationLaunch.pending.value != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) unawaited(_consumeNotificationLaunch());
          });
        }

        final inboxStrip = SafeArea(
          bottom: false,
          child: StreamBuilder<int>(
            stream: _watchInboxUnreadCount(),
            initialData: _cachedInboxUnread,
            builder: (context, snap) {
              final unread = snap.data ?? _cachedInboxUnread;
              return InboxUnreadStrip(unreadCount: unread);
            },
          ),
        );

        final coachOverlay = ListenableBuilder(
          listenable: _coachTour,
          builder: (context, _) => CoachTourOverlay(controller: _coachTour),
        );

        final tabBody = IndexedStack(
          index: safeIndex,
          children: pages,
        );

        // Why: Private AI lives in Lounge only — no shell floater/FAB.
        Widget shellBody;
        if (useRail) {
          final scheme = Theme.of(context).colorScheme;
          final railDestinations = <NavigationRailDestination>[
            for (var i = 0; i < navItems.length; i++)
              NavigationRailDestination(
                icon: _railGlyph(
                  context,
                  navItems[i],
                  selected: false,
                  color: scheme.onSurfaceVariant,
                ),
                selectedIcon: _railGlyph(
                  context,
                  navItems[i],
                  selected: true,
                  color: scheme.primary,
                ),
                label: Text(navItems[i].label),
              ),
          ];
          shellBody = Row(
            children: [
              SafeArea(
                right: false,
                child: NavigationRail(
                  selectedIndex: safeIndex,
                  onDestinationSelected: _selectShellTab,
                  labelType: NavigationRailLabelType.all,
                  destinations: railDestinations,
                ),
              ),
              const VerticalDivider(width: 1, thickness: 1),
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Scaffold(body: SafeArea(top: false, child: tabBody)),
                    // Why: coach tour still needs a measurable nav target.
                    Positioned(
                      left: 0,
                      top: 0,
                      bottom: 0,
                      width: 80,
                      child: IgnorePointer(
                        child: SizedBox.expand(key: CoachTourTargets.navBar),
                      ),
                    ),
                    coachOverlay,
                  ],
                ),
              ),
            ],
          );
        } else {
          shellBody = Stack(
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
                          bottom: keyboardOpen ? 0 : bottomClearance,
                        ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: tabBody,
                  ),
                ),
              ),
              // Why: withImpeller is a full-screen visual overlay; the package
              // pass-through-hits path keeps Chat composers tappable. Zero
              // bottom padding so it does not restack the home-indicator.
              MediaQuery(
                data: MediaQuery.of(context).removePadding(
                  removeBottom: true,
                ),
                child: GudgideLiquidBottomNav(
                  items: navItems,
                  currentIndex: safeIndex,
                  onIndexChanged: _selectShellTab,
                  theme: glassTheme,
                  visibility: !keyboardOpen,
                  hideLabels: false,
                  pillGrowHeight: pillGrowHeight,
                  // Liquid morph under sharp Overlay (mag 1.0 = no peek).
                  magnification: 1.0,
                  distortion: 0.12,
                  distortionWidth: 18,
                  chromaticAberration: 0,
                ),
              ),
              // Why: Impeller nav is a full-screen Stack — do not hang the
              // coach GlobalKey on it or nav holes become tall screen strips
              // and the tooltip can sit off-screen. Measure only the bar band.
              Positioned(
                left: glassTheme.barHorizontalMargin,
                right: glassTheme.barHorizontalMargin,
                bottom: barBottomGap,
                height: glassTheme.barHeight,
                child: IgnorePointer(
                  child: SizedBox.expand(key: CoachTourTargets.navBar),
                ),
              ),
              coachOverlay,
            ],
          );
        }

        return AppNavScope(
          controller: _appNav,
          child: CoachTourScope(
            controller: _coachTour,
            // Why: status-bar inset once at the top so the unread strip can
            // appear/disappear without double-padding tab bodies.
            child: Column(
              children: [
                inboxStrip,
                Expanded(child: shellBody),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Builds rail icons from the same [LiquidGlassNavItem] glyph builders.
  static Widget _railGlyph(
    BuildContext context,
    LiquidGlassNavItem item, {
    required bool selected,
    required Color color,
  }) {
    const size = 24.0;
    final builder = item.iconBuilder;
    if (builder != null) {
      return builder(
        context,
        LiquidGlassNavGlyph(color: color, size: size, selected: selected),
      );
    }
    return IconTheme(
      data: IconThemeData(color: color, size: size),
      child: selected ? (item.activeIcon ?? item.icon) : item.icon,
    );
  }
}
