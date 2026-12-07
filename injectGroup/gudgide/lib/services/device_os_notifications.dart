import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:gudgide/core/notification_sounds.dart';
import 'package:gudgide/features/notifications/notification_open.dart';
import 'package:gudgide/features/notifications/reminder_alarm_watch.dart';
import 'package:gudgide/services/device_reminder_cleanup.dart';
import 'package:gudgide/services/native_reminder_alarm.dart';
import 'package:gudgide/services/notification_sound_service.dart';
import 'package:gudgide/widgets/profile_photo_avatar.dart';
import 'package:http/http.dart' as http;

/// Stable OS id for the single replaceable chat-unread shade row.
@visibleForTesting
int osChatUnreadNotificationId() => 920001;

/// Stable OS id for a generic inbox summary when no inbox doc id is known.
@visibleForTesting
int osInboxSummaryNotificationId() => 930001;

/// Stable OS id for one inbox doc so mark-read can cancel that NC row.
@visibleForTesting
int osInboxItemNotificationId(String notificationId) {
  final raw = notificationId.trim();
  if (raw.isEmpty) return osInboxSummaryNotificationId();
  // Why: keep ids in 930010..938201 so Workspace locals (1–179) stay untouched.
  final slot = raw.hashCode & 0x1fff;
  return 930010 + slot;
}

/// Bridges in-app alert bumps to OS notification shade + app icon badge.
///
/// Why: FCM is deferred, but while the process is alive we can still surface
/// chat/inbox activity as native banners (sound + vibration) and keep the
/// launcher badge in sync. Workspace deadlines stay on
/// [WorkspaceLocalNotifications]. Tapping a banner opens the exact deep link
/// via [NotificationLaunch] (not only resuming the app).
///
/// Read/countdown contract (native iOS/Android):
/// - Chat uses one replaceable shade row; badge + body update as unread drops.
/// - Inbox rows use a stable id per Firestore notification doc; mark-read
///   cancels that delivered row and the icon badge counts down via
///   [reconcileUnreadTotals] / [syncBadge].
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

  bool _ready = false;
  bool _observingLifecycle = false;
  bool _launchDetailsConsumed = false;
  AppLifecycleState _lifecycle = AppLifecycleState.resumed;
  int _lastBadge = -1;
  int _cachedBadgeTotal = 0;
  bool _cachedNotificationsEnabled = true;
  final Set<int> _postedInboxOsIds = <int>{};

  /// When non-null, overrides [isBackgrounded] (OS smoke harness / tests only).
  bool? debugBackgroundedOverride;

  bool get isBackgrounded {
    final override = debugBackgroundedOverride;
    if (override != null) return override;
    return _lifecycle == AppLifecycleState.paused ||
        _lifecycle == AppLifecycleState.inactive ||
        _lifecycle == AppLifecycleState.hidden ||
        _lifecycle == AppLifecycleState.detached;
  }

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
      NativeReminderAlarm.instance.ensureIncomingBound();
      // Why: wipe orphan AlarmKit/FLN leftover from invented Journey dues
      // before cold-start drain — otherwise two `_slot_` stashes become two
      // full-screen rings on the first open after a TestFlight update.
      await purgeOrphanReminderStateAfterUpgradeIfNeeded();
      await _consumeLaunchDetails();
      // Why: Android AlarmClock / iOS AlarmKit Open may have stashed a payload.
      await NativeReminderAlarm.instance.consumePendingLaunch();
      // Why: Open intent can stash after first drain when foregrounding.
      await Future<void>.delayed(const Duration(milliseconds: 450));
      await NativeReminderAlarm.instance.consumePendingLaunch();
    } catch (e) {
      debugPrint('device_os_notifications_init: $e');
    }
  }

  void _onNotificationResponse(NotificationResponse response) {
    final target = decodeOsNotificationPayload(response.payload);
    if (target == null) return;
    // Why: cancel ongoing alarm shade row once the member engages the session.
    final id = response.id;
    if (target.alarm && id != null) {
      unawaited(_plugin.cancel(id: id));
    }
    routeOsNotificationOpen(target);
  }

  /// Cold start: OS opened the app from a shade tap before Dart was ready.
  Future<void> _consumeLaunchDetails() async {
    if (_launchDetailsConsumed) return;
    _launchDetailsConsumed = true;
    try {
      final details = await _plugin.getNotificationAppLaunchDetails();
      if (details?.didNotificationLaunchApp != true) return;
      final response = details!.notificationResponse;
      final target = decodeOsNotificationPayload(response?.payload);
      if (target == null) return;
      final id = response?.id;
      if (target.alarm && id != null) {
        unawaited(_plugin.cancel(id: id));
      }
      routeOsNotificationOpen(target);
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
      // Why: Workspace reminder alarms need exact fire + full-screen intent.
      try {
        await android?.requestExactAlarmsPermission();
      } catch (e) {
        debugPrint('android_exact_alarm_permission_failed: ${e.runtimeType}');
      }
      try {
        await android?.requestFullScreenIntentPermission();
      } catch (e) {
        debugPrint('android_fsi_permission_failed: ${e.runtimeType}');
      }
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
      // Why: AlarmKit is a separate iOS 26+ consent from UNUserNotification.
      try {
        await NativeReminderAlarm.instance.requestAuthorization();
      } catch (e) {
        debugPrint('ios_alarmkit_permission_failed: ${e.runtimeType}');
      }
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
    final wasBackgrounded = isBackgrounded;
    _lifecycle = state;
    // Why: shade rows posted while away must not stick after the member
    // returns — icon badge still reflects unread via [syncBadge].
    if (wasBackgrounded && !isBackgrounded) {
      unawaited(_clearShadeOnForeground());
      // Why: Dart timers pause while exited — catch overdue Workspace alarms
      // and show the full-screen ring UI as soon as we are foreground again.
      // Why: always drain native stash AND catch-up. Island body taps often
      // open the app without Open intent; either/or left members on calendar.
      unawaited(() async {
        await NativeReminderAlarm.instance.consumePendingLaunch();
        // Why: Island Open may stash after lifecycle resume (foreground race).
        await Future<void>.delayed(const Duration(milliseconds: 450));
        await NativeReminderAlarm.instance.consumePendingLaunch();
        ReminderAlarmWatch.instance.onAppResumed();
      }());
    }
  }

  Future<void> _clearShadeOnForeground() async {
    if (kIsWeb || !_ready) return;
    if (!_cachedNotificationsEnabled) {
      await clearChatAndInboxOsAlerts();
      await syncBadge(0);
      return;
    }
    await clearChatOsAlert();
    await clearInboxOsAlerts();
    await syncBadge(_cachedBadgeTotal);
  }

  /// Posts or refreshes the single chat unread OS row; cancels when count is 0.
  ///
  /// Why: while the window is focused, in-app tone + gold strip already cue the
  /// member — do not leave a lasting Notification Center row. Shade posts only
  /// when the process is backgrounded/hidden.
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
    _cachedBadgeTotal = badgeTotal < 0 ? 0 : badgeTotal;
    _cachedNotificationsEnabled = notificationsEnabled;
    if (kIsWeb || !notificationsEnabled) {
      await clearChatOsAlert();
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

    if (unreadCount <= 0) {
      await clearChatOsAlert();
      await syncBadge(badgeTotal);
      return;
    }

    // Why: focused window → badge only. Cancel any shade row posted while
    // away so NC does not keep a sticky chat alert after the member returns.
    if (!isBackgrounded) {
      await clearChatOsAlert();
      await syncBadge(badgeTotal);
      return;
    }

    // Why: onChatTab is ignored while away — shade must wake the member.
    await _showChatSummary(
      unreadCount: unreadCount,
      badgeTotal: badgeTotal,
      messageTone: messageTone,
      vibrationEnabled: vibrationEnabled,
      openTarget: openTarget,
      presentAlert: true,
    );
    if (!isBackgrounded) {
      await clearChatOsAlert();
    }
    await syncBadge(badgeTotal);
  }

  /// Posts a system/inbox alert when the app is away from the foreground.
  ///
  /// Why: focused members already get in-app sound/haptic + the gold strip;
  /// OS NC is for catch-up when the window is not active.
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
    bool personStyle = false,
    String? personName,
    String? personKey,
    String? personPhotoUrl,
    NotificationOpenTarget? openTarget,
  }) async {
    _cachedBadgeTotal = badgeTotal < 0 ? 0 : badgeTotal;
    _cachedNotificationsEnabled = notificationsEnabled;
    if (kIsWeb || !notificationsEnabled) {
      await clearInboxOsAlerts();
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

    if (unreadCount <= 0) {
      await clearInboxOsAlerts();
      await syncBadge(badgeTotal);
      return;
    }

    // Why: focused window → gold strip + icon badge only; drop shade rows so
    // a backgrounded inbox banner cannot stick after the member is back.
    if (!isBackgrounded) {
      await clearInboxOsAlerts();
      await syncBadge(badgeTotal);
      return;
    }

    // Why: onProfileTab is ignored while away — shade must wake the member.
    final notifId = openTarget?.notificationId?.trim();
    final osId = (notifId != null && notifId.isNotEmpty)
        ? osInboxItemNotificationId(notifId)
        : osInboxSummaryNotificationId();
    _postedInboxOsIds.add(osId);
    final target = openTarget ??
        const NotificationOpenTarget(deepLink: 'profile.notifications');
    final resolvedTitle = (title != null && title.trim().isNotEmpty)
        ? title.trim()
        : 'gudgide';
    final resolvedBody = (body != null && body.trim().isNotEmpty)
        ? body.trim()
        : (unreadCount == 1
            ? 'You have 1 new alert'
            : 'You have $unreadCount new alerts');
    final usePerson = personStyle ||
        (personName != null && personName.trim().isNotEmpty);
    Uint8List? personIconBytes;
    if (usePerson) {
      personIconBytes = await _downloadPersonIcon(personPhotoUrl);
    }
    final details = usePerson
        ? _sounds.detailsForMessage(
            messageTone,
            vibrationEnabled: vibrationEnabled,
            badgeNumber: badgeTotal,
            personIconBytes: personIconBytes,
            personName: (personName != null && personName.trim().isNotEmpty)
                ? personName.trim()
                : resolvedTitle,
            personKey: personKey,
            messageText: resolvedBody,
          )
        : _sounds.detailsForSystem(
            systemTone,
            vibrationEnabled: vibrationEnabled,
            badgeNumber: badgeTotal,
          );
    try {
      await _plugin.show(
        id: osId,
        title: resolvedTitle,
        body: resolvedBody,
        notificationDetails: details,
        payload: encodeOsNotificationPayload(target),
      );
      // Why: race if lifecycle flipped to resumed mid-await — drop the row
      // so NC never keeps a focused-window alert.
      if (!isBackgrounded) {
        await _plugin.cancel(id: osId);
        _postedInboxOsIds.remove(osId);
      }
    } catch (e) {
      debugPrint('device_os_inbox_show_failed: ${e.runtimeType}');
    }
    await syncBadge(badgeTotal);
  }

  /// Best-effort avatar bytes for Android MessagingStyle / largeIcon.
  ///
  /// Why: closed-app FCM already attaches `imageUrl`; process-alive shade needs
  /// local bytes. Fail soft so a CDN blip never blocks the banner.
  Future<Uint8List?> _downloadPersonIcon(String? photoUrl) async {
    final url = ProfilePhotoAvatar.httpUrl(photoUrl ?? '');
    if (url == null || !url.startsWith('https://')) return null;
    try {
      final response = await http
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 3));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        return null;
      }
      final bytes = response.bodyBytes;
      // Why: keep shade payloads small — skip huge originals.
      if (bytes.isEmpty || bytes.length > 512 * 1024) return null;
      return bytes;
    } catch (e) {
      debugPrint('device_os_person_icon_failed: ${e.runtimeType}');
      return null;
    }
  }

  /// Keeps icon badge + shade rows aligned when unread drops (per-read countdown).
  Future<void> reconcileUnreadTotals({
    required int chatUnread,
    required int inboxUnread,
    required bool notificationsEnabled,
    required bool vibrationEnabled,
    required String? messageSoundId,
    required String? systemSoundId,
  }) async {
    if (kIsWeb) return;
    final chat = chatUnread < 0 ? 0 : chatUnread;
    final inbox = inboxUnread < 0 ? 0 : inboxUnread;
    final total = chat + inbox;
    _cachedBadgeTotal = total;
    _cachedNotificationsEnabled = notificationsEnabled;
    if (!notificationsEnabled) {
      await clearChatAndInboxOsAlerts();
      await syncBadge(0);
      return;
    }
    await ensureInitialized(
      messageTone: GudgideNotificationSound.fromId(
        messageSoundId,
        fallback: GudgideNotificationSound.messageDefault,
      ),
      systemTone: GudgideNotificationSound.fromId(
        systemSoundId,
        fallback: GudgideNotificationSound.systemDefault,
      ),
      vibrationEnabled: vibrationEnabled,
    );
    if (!_ready) return;

    // Why: never re-show a quiet chat row here — that replaced a just-posted
    // loud banner (same stable id) and killed sound/NC for @mentions.
    if (chat <= 0) {
      await clearChatOsAlert();
    }
    if (inbox <= 0) {
      await clearInboxOsAlerts();
    }
    await syncBadge(total);
  }

  /// Removes the delivered OS row for one (or more) inbox docs after mark-read.
  Future<void> dismissInboxOsAlerts(Iterable<String> notificationIds) async {
    if (kIsWeb) return;
    if (!_ready) {
      await ensureInitialized();
      if (!_ready) return;
    }
    for (final raw in notificationIds) {
      final id = raw.trim();
      if (id.isEmpty) continue;
      final osId = osInboxItemNotificationId(id);
      try {
        await _plugin.cancel(id: osId);
      } catch (e) {
        debugPrint('device_os_inbox_cancel_failed: ${e.runtimeType}');
      }
      _postedInboxOsIds.remove(osId);
    }
  }

  Future<void> clearChatOsAlert() async {
    if (kIsWeb) return;
    if (!_ready) {
      await ensureInitialized();
      if (!_ready) return;
    }
    try {
      await _plugin.cancel(id: osChatUnreadNotificationId());
    } catch (e) {
      debugPrint('device_os_chat_cancel_failed: ${e.runtimeType}');
    }
  }

  Future<void> clearInboxOsAlerts() async {
    if (kIsWeb) return;
    if (!_ready) {
      await ensureInitialized();
      if (!_ready) return;
    }
    final ids = <int>{
      osInboxSummaryNotificationId(),
      ..._postedInboxOsIds,
    };
    for (final id in ids) {
      try {
        await _plugin.cancel(id: id);
      } catch (e) {
        debugPrint('device_os_inbox_clear_failed: ${e.runtimeType}');
      }
    }
    _postedInboxOsIds.clear();
  }

  Future<void> clearChatAndInboxOsAlerts() async {
    await clearChatOsAlert();
    await clearInboxOsAlerts();
    // Why: also wipe legacy stacked ids from older builds (920xxx / 930xxx).
    await _clearDeliveredChatAndInboxNative();
  }

  Future<void> _showChatSummary({
    required int unreadCount,
    required int badgeTotal,
    required GudgideNotificationSound messageTone,
    required bool vibrationEnabled,
    required NotificationOpenTarget? openTarget,
    required bool presentAlert,
  }) async {
    final target = openTarget ??
        const NotificationOpenTarget(deepLink: 'chat.home');
    try {
      await _plugin.show(
        id: osChatUnreadNotificationId(),
        title: 'New chat activity',
        body: unreadCount == 1
            ? 'You have 1 unread message'
            : 'You have $unreadCount unread messages',
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            NotificationSoundService.messageChannelId,
            'Chat messages',
            channelDescription: 'New community chat activity',
            importance: presentAlert ? Importance.high : Importance.low,
            priority: presentAlert ? Priority.high : Priority.low,
            playSound: presentAlert,
            enableVibration: presentAlert && vibrationEnabled,
            channelShowBadge: true,
            number: badgeTotal,
            onlyAlertOnce: !presentAlert,
            silent: !presentAlert,
            category: AndroidNotificationCategory.message,
          ),
          iOS: DarwinNotificationDetails(
            sound: presentAlert ? '${messageTone.platformFileName}.wav' : null,
            presentAlert: presentAlert,
            presentBanner: presentAlert,
            // Why: list=false when quiet so ephemeral posts do not stick in NC.
            presentList: presentAlert,
            presentSound: presentAlert,
            presentBadge: true,
            badgeNumber: badgeTotal,
          ),
          macOS: DarwinNotificationDetails(
            sound: presentAlert ? '${messageTone.platformFileName}.wav' : null,
            presentAlert: presentAlert,
            presentBanner: presentAlert,
            presentList: presentAlert,
            presentSound: presentAlert,
            presentBadge: true,
            badgeNumber: badgeTotal,
          ),
        ),
        payload: encodeOsNotificationPayload(target),
      );
    } catch (e) {
      debugPrint('device_os_chat_show_failed: ${e.runtimeType}');
    }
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
    if (safe == 0) {
      // Why: zero means caught up — drop stacked chat/inbox NC rows so the
      // OS list count matches the icon badge (Workspace deadlines stay).
      await clearChatAndInboxOsAlerts();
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

  /// Removes leftover chat/inbox delivered rows (legacy stacked ids included).
  Future<void> _clearDeliveredChatAndInboxNative() async {
    if (kIsWeb) return;
    if (defaultTargetPlatform != TargetPlatform.iOS &&
        defaultTargetPlatform != TargetPlatform.macOS) {
      return;
    }
    try {
      await _badgeChannel.invokeMethod<void>('clearDeliveredChatAndInbox');
    } catch (e) {
      debugPrint('device_os_clear_delivered_failed: ${e.runtimeType}');
    }
  }

  void dispose() {
    if (_observingLifecycle) {
      WidgetsBinding.instance.removeObserver(this);
      _observingLifecycle = false;
    }
  }
}
