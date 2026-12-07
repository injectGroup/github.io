import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:gudgide/core/app_haptics.dart';
import 'package:gudgide/core/notification_sounds.dart';

/// Owns continuous ringtone + vibration for a Workspace reminder alarm.
///
/// Why: OS notification sound/vibe are one-shot; the full-screen session must
/// keep ringing until the member swipes to open (or the controller is stopped).
class ReminderAlarmController {
  ReminderAlarmController({AudioPlayer? player})
      : _player = player ?? AudioPlayer(),
        _ownsPlayer = player == null;

  final AudioPlayer _player;
  final bool _ownsPlayer;
  Timer? _vibeTimer;
  bool _running = false;

  bool get isRunning => _running;

  Future<void> start({
    required GudgideNotificationSound tone,
    required bool vibrationEnabled,
  }) async {
    if (_running) return;
    _running = true;
    try {
      await _player.stop();
      await _player.setReleaseMode(ReleaseMode.loop);
      await _player.play(AssetSource('sounds/gg_${tone.id}.wav'));
    } catch (e) {
      debugPrint('reminder_alarm_audio_failed: ${e.runtimeType}');
    }
    _vibeTimer?.cancel();
    if (vibrationEnabled && !kIsWeb) {
      // Why: platform haptics are pulses — repeat until swipe stops the alarm.
      unawaited(AppHaptics.warning());
      _vibeTimer = Timer.periodic(const Duration(milliseconds: 900), (_) {
        unawaited(AppHaptics.warning());
      });
    }
  }

  Future<void> stop() async {
    _running = false;
    _vibeTimer?.cancel();
    _vibeTimer = null;
    try {
      // Why: platform audio can hang in tests / after a failed play — bound it.
      await _player.stop().timeout(const Duration(milliseconds: 400));
    } catch (e) {
      debugPrint('reminder_alarm_stop_failed: ${e.runtimeType}');
    }
  }

  Future<void> dispose() async {
    await stop();
    if (_ownsPlayer) {
      await _player.dispose();
    }
  }
}
