import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:gudgide/core/notification_sounds.dart';
import 'package:gudgide/features/notifications/notification_open.dart';
import 'package:gudgide/services/notification_sound_service.dart';

/// Bridges in-app alert bumps to OS notification shade + app icon badge.
///
/// Why: FCM is deferred, but while the process is alive we can still surface
/// chat/inbox activity as native banners (sound + vibration) and keep the
/// launcher badge in sync. Workspace deadlines stay on
/// [WorkspaceLocalNotifications]. Tapping a banner opens the exact deep link
/// via [NotificationLaunch] (not only resuming the app).
class DeviceOsNotifications with WidgetsBindingObserver {
  DeviceOsNotifications._(this._plugin, this._sounds);

  factory DeviceOsNotifications({
    FlutterLocalNotificationsPlugin? plugin,
    NotificationSoundService? sounds,
  }) {
    final shared = plugin ?? sharedPlugin;
    return DeviceOsNotifications._(
      shared,
      sounds ?? NotificationSoundService(plugin: shared),
    );
  }

  /// Shared plugin so Workspace locals and sound channels hit the same init.
  static final FlutterLocalNotificationsPlugin sharedPlugin =
      FlutterLocalNotificationsPlugin();

  static final DeviceOsNotifications instance = DeviceOsNotifications();

  final FlutterLocalNotificationsPlugin _plugin;
  final NotificationSoundService _sounds;

  static const _badgeChannel = MethodChannel('gudgide/app_badge');
  static const _badgeSyncId = 910001;
  static const _messageNotifBase = 920000;
  static const _systemNotifBase = 930000;

  bool _ready = false;
  bool _observingLifecycle = false;
  bool _launchDetailsConsumed = false;
  AppLifecycleState _lifecycle = AppLifecycleState.resumed;
  int _lastBadge = -1;
  int _messageSeq = 0;
  int _systemSeq = 0;

  bool get isBackgrounded =>
      _lifecycle == AppLifecycleState.paused ||
      _lifecycle == AppLifecycleState.inactive ||
      _lifecycle == AppLifecycleState.hidden ||
      _lifecycle == AppLifecycleState.detached;

  FlutterLocalNotificationsPlugin get plugin => _plugin;

  Future<void> ensureInitialized({
    GudgideNotificationSound messageTone =
        GudgideNotificationSound.messageDefault,
    GudgideNotificationSound systemTone =
        GudgideNotificationSound.systemDefault,
    bool vibrationEnabled = true,
  }) async {
    if (kIsWeb) return;
    if (!_observingLifecycle) {
      WidgetsBinding.instance.addObserver(this);
      _observingLifecycle = true;
      _lifecycle =
          WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed;
    }
    if (_ready) {
      await _sounds.ensureChannels(
        messageTone: messageTone,
        systemTone: systemTone,
        vibrationEnabled: vibrationEnabled,
      );
      return;
    }
    try {
      const android = AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwin = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestSoundPermission: true,
        requestBadgePermission: true,
        defaultPresentAlert: true,
        defaultPresentSound: true,
        defaultPresentBadge: true,
        defaultPresentBanner: true,
        defaultPresentList: true,
      );
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: android,
          iOS: darwin,
          // Why: desktop Flutter builds need macOS settings or show() no-ops.
          macOS: darwin,
        ),
        onDidReceiveNotificationResponse: _onNotificationResponse,
      );
      await requestPermissions();
      await _sounds.ensureChannels(
        messageTone: messageTone,
        systemTone: systemTone,
        vibrationEnabled: vibrationEnabled,
      );
      _ready = true;
      await _consumeLaunchDetails();
    } catch (e) {
      debugPrint('device_os_notifications_init: $e');
    }
  }

  void _onNotificationResponse(NotificationResponse response) {
    final target = decodeOsNotificationPayload(response.payload);
    if (target == null) return;
    NotificationLaunch.request(target);
  }

  /// Cold start: OS opened the app from a shade tap before Dart was ready.
  Future<void> _consumeLaunchDetails() async {
    if (_launchDetailsConsumed) return;
    _launchDetailsConsumed = true;
    try {
      final details = await _plugin.getNotificationAppLaunchDetails();
      if (details?.didNotificationLaunchApp != true) return;
      final target = decodeOsNotificationPayload(
        details!.notificationResponse?.payload,
      );
      if (target == null) return;
      NotificationLaunch.request(target);
    } catch (e) {
      debugPrint('device_os_launch_details_failed: ${e.runtimeType}');
    }
  }

  Future<bool> requestPermissions() async {
    if (kIsWeb) return false;
    var granted = false;
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final androidOk = await android?.requestNotificationsPermission();
      if (androidOk == true) granted = true;
    } catch (e) {
      debugPrint('android_notification_permission_failed: ${e.runtimeType}');
    }
    try {
      final ios = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      final iosOk = await ios?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      if (iosOk == true) granted = true;
    } catch (e) {
      debugPrint('ios_notification_permission_failed: ${e.runtimeType}');
    }
    try {
      final macos = _plugin.resolvePlatformSpecificImplementation<
          MacOSFlutterLocalNotificationsPlugin>();
      final macosOk = await macos?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      if (macosOk == true) granted = true;
    } catch (e) {
      debugPrint('macos_notification_permission_failed: ${e.runtimeType}');
    }
    return granted;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _lifecycle = state;
  }

  /// Posts a chat alert to the OS shade when the member is away from Chat /
  /// the app is backgrounded; always refreshes the icon badge.
  Future<void> onChatUnreadBump({
    required int unreadCount,
    required int badgeTotal,
    required bool notificationsEnabled,
    required bool vibrationEnabled,
    required String? messageSoundId,
    required String? systemSoundId,
    bool onChatTab = false,
    NotificationOpenTarget? openTarget,
  }) async {
    if (kIsWeb || !notificationsEnabled) {
      await syncBadge(0);
      return;
    }
    final messageTone = GudgideNotificationSound.fromId(
      messageSoundId,
      fallback: GudgideNotificationSound.messageDefault,
    );
    final systemTone = GudgideNotificationSound.fromId(
      systemSoundId,
      fallback: GudgideNotificationSound.systemDefault,
    );
    await ensureInitialized(
      messageTone: messageTone,
      systemTone: systemTone,
      vibrationEnabled: vibrationEnabled,
    );
    if (!_ready) return;

    final shouldPopup = !onChatTab || isBackgrounded;
    if (shouldPopup && unreadCount > 0) {
      _messageSeq = (_messageSeq + 1) % 8000;
      final target = openTarget ??
          const NotificationOpenTarget(deepLink: 'chat.home');
      try {
        await _plugin.show(
          id: _messageNotifBase + _messageSeq,
          title: 'New chat activity',
          body: unreadCount == 1
              ? 'You have 1 unread message'
              : 'You have $unreadCount unread messages',
          notificationDetails: _sounds.detailsForMessage(
            messageTone,
            vibrationEnabled: vibrationEnabled,
            badgeNumber: badgeTotal,
          ),
          payload: encodeOsNotificationPayload(target),
        );
      } catch (e) {
        debugPrint('device_os_chat_show_failed: ${e.runtimeType}');
      }
    }
    await syncBadge(badgeTotal);
  }

  /// Posts a system/inbox alert when Profile is not focused or app is away.
  Future<void> onInboxUnreadBump({
    required int unreadCount,
    required int badgeTotal,
    required bool notificationsEnabled,
    required bool vibrationEnabled,
    required String? messageSoundId,
    required String? systemSoundId,
    bool onProfileTab = false,
    String? title,
    String? body,
    NotificationOpenTarget? openTarget,
  }) async {
    if (kIsWeb || !notificationsEnabled) {
      await syncBadge(0);
      return;
    }
    final messageTone = GudgideNotificationSound.fromId(
      messageSoundId,
      fallback: GudgideNotificationSound.messageDefault,
    );
    final systemTone = GudgideNotificationSound.fromId(
      systemSoundId,
      fallback: GudgideNotificationSound.systemDefault,
    );
    await ensureInitialized(
      messageTone: messageTone,
      systemTone: systemTone,
      vibrationEnabled: vibrationEnabled,
    );
    if (!_ready) return;

    final shouldPopup = !onProfileTab || isBackgrounded;
    if (shouldPopup && unreadCount > 0) {
      _systemSeq = (_systemSeq + 1) % 8000;
      final target = openTarget ??
          const NotificationOpenTarget(deepLink: 'profile.notifications');
      try {
        await _plugin.show(
          id: _systemNotifBase + _systemSeq,
          title: (title != null && title.trim().isNotEmpty)
              ? title.trim()
              : 'gudgide',
          body: (body != null && body.trim().isNotEmpty)
              ? body.trim()
              : (unreadCount == 1
                  ? 'You have 1 new alert'
                  : 'You have $unreadCount new alerts'),
          notificationDetails: _sounds.detailsForSystem(
            systemTone,
            vibrationEnabled: vibrationEnabled,
            badgeNumber: badgeTotal,
          ),
          payload: encodeOsNotificationPayload(target),
        );
      } catch (e) {
        debugPrint('device_os_inbox_show_failed: ${e.runtimeType}');
      }
    }
    await syncBadge(badgeTotal);
  }

  /// Keeps the home-screen / launcher badge aligned with unread totals.
  Future<void> syncBadge(int count) async {
    if (kIsWeb) return;
    final safe = count < 0 ? 0 : count;
    if (safe == _lastBadge && _ready) return;
    if (!_ready) {
      await ensureInitialized();
      if (!_ready) return;
    }
    _lastBadge = safe;
    // Why: Darwin badge via MethodChannel — empty badge-only local posts fail
    // on newer iOS (UNErrorDomain). Android still needs a silent shade entry
    // with `number` for launchers that support notification badges.
    try {
      await _badgeChannel.invokeMethod<void>('setBadgeCount', safe);
    } catch (e) {
      debugPrint('device_os_badge_channel_failed: ${e.runtimeType}');
    }
    if (defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    // Why: many OEM launchers (incl. Chinese ROMs) only show a numeric badge
    // when a real shade notification exists on a channel with showBadge.
    // Importance.low is often ignored for badges — use default + silent so the
    // entry stays quiet but still binds the count.
    try {
      await _plugin.show(
        id: _badgeSyncId,
        title: 'gudgide',
        body: safe == 0 ? 'All caught up' : '$safe unread',
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            NotificationSoundService.systemChannelId,
            'System alerts',
            channelDescription: 'Journey, Workspace, and account alerts',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
            playSound: false,
            enableVibration: false,
            channelShowBadge: true,
            number: safe,
            onlyAlertOnce: true,
            showWhen: false,
            silent: true,
            ongoing: false,
            autoCancel: false,
          ),
        ),
      );
      if (safe == 0) {
        await _plugin.cancel(id: _badgeSyncId);
      }
    } catch (e) {
      debugPrint('device_os_badge_sync_failed: ${e.runtimeType}');
    }
  }

  void dispose() {
    if (_observingLifecycle) {
      WidgetsBinding.instance.removeObserver(this);
      _observingLifecycle = false;
    }
  }
}
