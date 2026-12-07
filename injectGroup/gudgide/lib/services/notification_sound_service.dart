import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:geolocator/geolocator.dart';
import 'package:gudgide/core/notification_sounds.dart';

/// Plays gudgide tones in-app and configures Android notification channels.
///
/// Why: Workspace deadlines already use `flutter_local_notifications`; chat and
/// system alerts need branded sounds without inventing a separate push stack.
class NotificationSoundService {
  NotificationSoundService({
    AudioPlayer? player,
    FlutterLocalNotificationsPlugin? plugin,
  })  : _player = player ?? _sharedPlayer,
        _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
        _ownsPlayer = player != null;

  /// Shared player for fire-and-forget chat/system cues (avoid leaks).
  static final AudioPlayer _sharedPlayer = AudioPlayer();

  final AudioPlayer _player;
  final FlutterLocalNotificationsPlugin _plugin;
  final bool _ownsPlayer;
  static bool _channelsReady = false;
  static String? _channelFingerprint;

  static const messageChannelId = 'gudgide_messages';
  static const systemChannelId = 'gudgide_system';
  // Why: bump when replacing gg_beacon.wav bytes so Android recreates the
  // channel instead of keeping a cached decode of the old siren asset.
  static const alarmChannelId = 'gudgide_alarms_v2';

  /// Short double-pulse so OS banners feel tactile (Android channel + details).
  static final Int64List _vibrationPattern =
      Int64List.fromList(const <int>[0, 180, 80, 180]);

  /// Longer alarm pulse for Workspace reminder full-screen intents.
  static final Int64List _alarmVibrationPattern =
      Int64List.fromList(const <int>[0, 600, 200, 600, 200, 600]);

  Future<void> play(
    GudgideNotificationSound tone, {
    bool notificationsEnabled = true,
  }) async {
    if (!notificationsEnabled) return;
    try {
      await _player.stop();
      await _player.play(AssetSource('sounds/gg_${tone.id}.wav'));
    } catch (e) {
      debugPrint('notification_sound_play_failed: ${e.runtimeType}');
    }
  }

  Future<void> playMessage({
    required String? soundId,
    bool notificationsEnabled = true,
  }) {
    return play(
      GudgideNotificationSound.fromId(
        soundId,
        fallback: GudgideNotificationSound.messageDefault,
      ),
      notificationsEnabled: notificationsEnabled,
    );
  }

  Future<void> playSystem({
    required String? soundId,
    bool notificationsEnabled = true,
  }) {
    return play(
      GudgideNotificationSound.fromId(
        soundId,
        fallback: GudgideNotificationSound.systemDefault,
      ),
      notificationsEnabled: notificationsEnabled,
    );
  }

  /// Ensures Android channels exist with the member's chosen sounds + vibration.
  ///
  /// Why: delete+recreate only when tone/vibration prefs change. Doing it on
  /// every unread bump races the OS and can drop live banners.
  Future<void> ensureChannels({
    required GudgideNotificationSound messageTone,
    required GudgideNotificationSound systemTone,
    GudgideNotificationSound alarmTone =
        GudgideNotificationSound.alarmDefault,
    bool vibrationEnabled = true,
  }) async {
    if (kIsWeb) return;
    // Why: include alarm tone so Settings changes recreate the channel sound.
    final fingerprint =
        '${messageTone.id}|${systemTone.id}|${alarmTone.id}|$vibrationEnabled';
    if (_channelsReady && _channelFingerprint == fingerprint) return;
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android == null) {
        _channelsReady = true;
        _channelFingerprint = fingerprint;
        return;
      }
      await android.deleteNotificationChannel(channelId: messageChannelId);
      await android.deleteNotificationChannel(channelId: systemChannelId);
      await android.deleteNotificationChannel(channelId: alarmChannelId);
      await android.createNotificationChannel(
        AndroidNotificationChannel(
          messageChannelId,
          'Chat messages',
          description: 'New community chat activity',
          importance: Importance.high,
          sound: RawResourceAndroidNotificationSound(
            messageTone.platformFileName,
          ),
          playSound: true,
          enableVibration: vibrationEnabled,
          vibrationPattern: vibrationEnabled ? _vibrationPattern : null,
          showBadge: true,
        ),
      );
      await android.createNotificationChannel(
        AndroidNotificationChannel(
          systemChannelId,
          'System alerts',
          description: 'Journey, Workspace, and account alerts',
          importance: Importance.high,
          sound: RawResourceAndroidNotificationSound(
            systemTone.platformFileName,
          ),
          playSound: true,
          enableVibration: vibrationEnabled,
          vibrationPattern: vibrationEnabled ? _vibrationPattern : null,
          showBadge: true,
        ),
      );
      await android.createNotificationChannel(
        AndroidNotificationChannel(
          alarmChannelId,
          'Workspace reminders',
          description: 'Full-screen Workspace deadline and reminder alarms',
          importance: Importance.max,
          sound: RawResourceAndroidNotificationSound(
            alarmTone.platformFileName,
          ),
          playSound: true,
          enableVibration: vibrationEnabled,
          vibrationPattern: vibrationEnabled ? _alarmVibrationPattern : null,
          showBadge: true,
          audioAttributesUsage: AudioAttributesUsage.alarm,
        ),
      );
      _channelsReady = true;
      _channelFingerprint = fingerprint;
    } catch (e) {
      debugPrint('notification_channels_failed: ${e.runtimeType}');
    }
  }

  bool get channelsReady => _channelsReady;

  /// Active (not timeSensitive) — we do not ship the Time Sensitive entitlement.
  static const InterruptionLevel _darwinLevel = InterruptionLevel.active;

  NotificationDetails detailsForSystem(
    GudgideNotificationSound tone, {
    bool vibrationEnabled = true,
    int? badgeNumber,
  }) {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        systemChannelId,
        'System alerts',
        channelDescription: 'Journey, Workspace, and account alerts',
        importance: Importance.high,
        priority: Priority.high,
        sound: RawResourceAndroidNotificationSound(tone.platformFileName),
        playSound: true,
        enableVibration: vibrationEnabled,
        vibrationPattern: vibrationEnabled ? _vibrationPattern : null,
        channelShowBadge: true,
        number: badgeNumber,
        category: AndroidNotificationCategory.status,
      ),
      iOS: DarwinNotificationDetails(
        sound: '${tone.platformFileName}.wav',
        presentAlert: true,
        presentBanner: true,
        presentList: true,
        presentSound: true,
        presentBadge: true,
        badgeNumber: badgeNumber,
        interruptionLevel: _darwinLevel,
      ),
      macOS: DarwinNotificationDetails(
        sound: '${tone.platformFileName}.wav',
        presentAlert: true,
        presentBanner: true,
        presentList: true,
        presentSound: true,
        presentBadge: true,
        badgeNumber: badgeNumber,
        interruptionLevel: _darwinLevel,
      ),
    );
  }

  /// Full-screen Workspace reminder alarm (Android FSI + max importance).
  ///
  /// Why: soft system banners are easy to miss; alarm-class locals wake the
  /// lock screen. Continuous ring/vibe continues in [ReminderAlarmController]
  /// after the Flutter route opens — OS sound alone is one-shot.
  ///
  /// Prefer [GudgideNotificationSound.alarmDefault] (Beacon) unless the member
  /// picked another tone under Settings → Calendar alarm sound.
  NotificationDetails detailsForAlarm(
    GudgideNotificationSound tone, {
    bool vibrationEnabled = true,
  }) {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        alarmChannelId,
        'Workspace reminders',
        channelDescription: 'Full-screen Workspace deadline and reminder alarms',
        importance: Importance.max,
        priority: Priority.max,
        sound: RawResourceAndroidNotificationSound(tone.platformFileName),
        playSound: true,
        enableVibration: vibrationEnabled,
        vibrationPattern: vibrationEnabled ? _alarmVibrationPattern : null,
        category: AndroidNotificationCategory.alarm,
        fullScreenIntent: true,
        visibility: NotificationVisibility.public,
        audioAttributesUsage: AudioAttributesUsage.alarm,
        ongoing: true,
        autoCancel: false,
        channelShowBadge: true,
      ),
      iOS: DarwinNotificationDetails(
        sound: '${tone.platformFileName}.wav',
        presentAlert: true,
        presentBanner: true,
        presentList: true,
        presentSound: true,
        presentBadge: true,
        interruptionLevel: _darwinLevel,
      ),
      macOS: DarwinNotificationDetails(
        sound: '${tone.platformFileName}.wav',
        presentAlert: true,
        presentBanner: true,
        presentList: true,
        presentSound: true,
        presentBadge: true,
        interruptionLevel: _darwinLevel,
      ),
    );
  }

  /// Beacon (or Settings alarm tone) with **no** banner/list chrome.
  ///
  /// Why: when AlarmKit owns Dynamic Island design, a full local alarm
  /// banner steals the look. Sound-only companion keeps fire-time audible
  /// without replacing Island Open chrome.
  NotificationDetails detailsForAlarmSoundOnly(
    GudgideNotificationSound tone, {
    bool vibrationEnabled = true,
  }) {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        alarmChannelId,
        'Workspace reminders',
        channelDescription: 'Full-screen Workspace deadline and reminder alarms',
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
        sound: RawResourceAndroidNotificationSound(tone.platformFileName),
        playSound: true,
        enableVibration: vibrationEnabled,
        vibrationPattern: vibrationEnabled ? _alarmVibrationPattern : null,
        category: AndroidNotificationCategory.alarm,
        fullScreenIntent: false,
        visibility: NotificationVisibility.public,
        audioAttributesUsage: AudioAttributesUsage.alarm,
        ongoing: false,
        autoCancel: true,
        channelShowBadge: false,
        silent: false,
      ),
      iOS: DarwinNotificationDetails(
        sound: '${tone.platformFileName}.wav',
        presentAlert: false,
        presentBanner: false,
        presentList: false,
        presentSound: true,
        presentBadge: false,
        interruptionLevel: _darwinLevel,
      ),
      macOS: DarwinNotificationDetails(
        sound: '${tone.platformFileName}.wav',
        presentAlert: false,
        presentBanner: false,
        presentList: false,
        presentSound: true,
        presentBadge: false,
        interruptionLevel: _darwinLevel,
      ),
    );
  }

  NotificationDetails detailsForMessage(
    GudgideNotificationSound tone, {
    bool vibrationEnabled = true,
    int? badgeNumber,
    Uint8List? personIconBytes,
    String? personName,
    String? personKey,
    String? messageText,
  }) {
    // Why: MessagingStyle + Person icon mirrors WhatsApp shade rows while the
    // process is alive (FCM handles force-quit separately).
    final hasPerson = personName != null && personName.trim().isNotEmpty;
    final hasIcon = personIconBytes != null && personIconBytes.isNotEmpty;
    final largeIcon =
        hasIcon ? ByteArrayAndroidBitmap(personIconBytes) : null;
    final personIcon =
        hasIcon ? ByteArrayAndroidIcon(personIconBytes) : null;
    final person = hasPerson
        ? Person(
            name: personName.trim(),
            key: personKey,
            icon: personIcon,
            important: true,
          )
        : null;
    final style = person == null
        ? null
        : MessagingStyleInformation(
            person,
            conversationTitle: null,
            groupConversation: false,
            messages: <Message>[
              Message(
                (messageText != null && messageText.trim().isNotEmpty)
                    ? messageText.trim()
                    : 'New message',
                DateTime.now(),
                person,
              ),
            ],
          );
    return NotificationDetails(
      android: AndroidNotificationDetails(
        messageChannelId,
        'Chat messages',
        channelDescription: 'New community chat activity',
        importance: Importance.high,
        priority: Priority.high,
        sound: RawResourceAndroidNotificationSound(tone.platformFileName),
        playSound: true,
        enableVibration: vibrationEnabled,
        vibrationPattern: vibrationEnabled ? _vibrationPattern : null,
        channelShowBadge: true,
        number: badgeNumber,
        category: AndroidNotificationCategory.message,
        largeIcon: largeIcon,
        styleInformation: style,
      ),
      iOS: DarwinNotificationDetails(
        sound: '${tone.platformFileName}.wav',
        presentAlert: true,
        presentBanner: true,
        presentList: true,
        presentSound: true,
        presentBadge: true,
        badgeNumber: badgeNumber,
        interruptionLevel: _darwinLevel,
      ),
      macOS: DarwinNotificationDetails(
        sound: '${tone.platformFileName}.wav',
        presentAlert: true,
        presentBanner: true,
        presentList: true,
        presentSound: true,
        presentBadge: true,
        badgeNumber: badgeNumber,
        interruptionLevel: _darwinLevel,
      ),
    );
  }

  /// Opens the OS app/notification settings so the member can tune hardware
  /// banners, badges, and channel sound overrides.
  Future<bool> openDeviceNotificationSettings() async {
    if (kIsWeb) return false;
    // Why: use the plugin's cross-platform entry first (Android / iOS / macOS).
    // Older code only probed Android then iOS, so macOS never opened, and a
    // falsey platform result skipped a working app-settings fallback too early.
    try {
      final opened = await _plugin.openAppNotificationSettings();
      if (opened == true) return true;
    } catch (e) {
      debugPrint('open_notification_settings_failed: ${e.runtimeType}');
    }
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final openedAndroid = await android?.openAppNotificationSettings();
      if (openedAndroid == true) return true;
    } catch (e) {
      debugPrint('open_android_notification_settings_failed: ${e.runtimeType}');
    }
    try {
      final ios = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      final openedIos = await ios?.openAppNotificationSettings();
      if (openedIos == true) return true;
    } catch (e) {
      debugPrint('open_ios_notification_settings_failed: ${e.runtimeType}');
    }
    try {
      final macos = _plugin.resolvePlatformSpecificImplementation<
          MacOSFlutterLocalNotificationsPlugin>();
      final openedMacos = await macos?.openAppNotificationSettings();
      if (openedMacos == true) return true;
    } catch (e) {
      debugPrint('open_macos_notification_settings_failed: ${e.runtimeType}');
    }
    try {
      return await Geolocator.openAppSettings();
    } catch (e) {
      debugPrint('open_app_settings_failed: ${e.runtimeType}');
      return false;
    }
  }

  Future<void> dispose() async {
    if (_ownsPlayer) await _player.dispose();
  }
}
