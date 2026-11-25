import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Thin wrapper around platform haptics so UI can buzz without importing
/// [HapticFeedback] everywhere — and so Settings can mute all tactile cues.
///
/// Why: passport flip / hold / delete and notification bumps should feel native
/// on phones; web and vibration-off profiles must stay silent.
///
/// Note: iOS Simulator and many desktop builds silently no-op platform haptics;
/// feedback is for physical devices. Prefer awaiting these helpers so the
/// platform channel flush is not dropped by a hot-reload race.
class AppHaptics {
  AppHaptics._();

  /// Synced from [UserProfile.notificationVibrationEnabled] (default on).
  static bool enabled = true;

  static bool get _canBuzz => !kIsWeb && enabled;

  static Future<void> _run(Future<void> Function() action, String tag) async {
    if (!_canBuzz) return;
    try {
      await action();
    } catch (e) {
      debugPrint('app_haptics_${tag}_failed: ${e.runtimeType}');
    }
  }

  /// Soft tick — page turn, selection, light confirm.
  static Future<void> light() => _run(HapticFeedback.lightImpact, 'light');

  /// Noticeable press — long-press / hold arming / drag threshold.
  static Future<void> medium() => _run(HapticFeedback.mediumImpact, 'medium');

  /// Stronger pulse — destructive confirm / delete committed.
  static Future<void> heavy() => _run(HapticFeedback.heavyImpact, 'heavy');

  /// Discrete picker / segment tick.
  static Future<void> selection() =>
      _run(HapticFeedback.selectionClick, 'selection');

  /// Soft success after a saved action.
  static Future<void> success() => _run(HapticFeedback.lightImpact, 'success');

  /// Warning / error buzz.
  static Future<void> warning() => _run(HapticFeedback.vibrate, 'warning');

  /// Arm a hold (long-press start) — same weight as [medium], named for call sites.
  static Future<void> hold() => medium();
}
