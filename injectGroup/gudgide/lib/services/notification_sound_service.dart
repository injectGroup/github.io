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

  static const messageChannelId = 'gudgide_messages';
  static const systemChannelId = 'gudgide_system';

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

  /// Ensures Android channels exist with the member's chosen sounds.
  Future<void> ensureChannels({
    required GudgideNotificationSound messageTone,
    required GudgideNotificationSound systemTone,
  }) async {
    if (kIsWeb) return;
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android == null) return;
      // Why: recreate so a Settings tone change updates the channel sound.
      await android.deleteNotificationChannel(channelId: messageChannelId);
      await android.deleteNotificationChannel(channelId: systemChannelId);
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
        ),
      );
      await android.createNotificationChannel(
        AndroidNotificationChannel(
          systemChannelId,
          'System alerts',
          description: 'Journey, Workspace, and account alerts',
          importance: Importance.defaultImportance,
          sound: RawResourceAndroidNotificationSound(
            systemTone.platformFileName,
          ),
          playSound: true,
        ),
      );
      _channelsReady = true;
    } catch (e) {
      debugPrint('notification_channels_failed: ${e.runtimeType}');
    }
  }

  bool get channelsReady => _channelsReady;

  NotificationDetails detailsForSystem(GudgideNotificationSound tone) {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        systemChannelId,
        'System alerts',
        channelDescription: 'Journey, Workspace, and account alerts',
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
        sound: RawResourceAndroidNotificationSound(tone.platformFileName),
        playSound: true,
      ),
      iOS: DarwinNotificationDetails(
        sound: '${tone.platformFileName}.wav',
        presentSound: true,
      ),
    );
  }

  NotificationDetails detailsForMessage(GudgideNotificationSound tone) {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        messageChannelId,
        'Chat messages',
        channelDescription: 'New community chat activity',
        importance: Importance.high,
        priority: Priority.high,
        sound: RawResourceAndroidNotificationSound(tone.platformFileName),
        playSound: true,
      ),
      iOS: DarwinNotificationDetails(
        sound: '${tone.platformFileName}.wav',
        presentSound: true,
      ),
    );
  }

  /// Opens the OS app/notification settings so the member can tune hardware
  /// banners, badges, and channel sound overrides.
  Future<bool> openDeviceNotificationSettings() async {
    if (kIsWeb) return false;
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
