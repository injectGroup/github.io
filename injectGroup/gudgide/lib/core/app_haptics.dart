import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Thin wrapper around platform haptics so UI can buzz without importing
/// [HapticFeedback] everywhere — and so Settings can mute all tactile cues.
///
/// Why: passport flip / hold / delete and notification bumps should feel native
/// on phones; web and vibration-off profiles must stay silent.
class AppHaptics {
  AppHaptics._();

  /// Synced from [UserProfile.notificationVibrationEnabled] (default on).
  static bool enabled = true;

  static bool get _canBuzz => !kIsWeb && enabled;

  /// Soft tick — page turn, selection, light confirm.
  static Future<void> light() async {
    if (!_canBuzz) return;
    try {
      await HapticFeedback.lightImpact();
    } catch (e) {
      debugPrint('app_haptics_light_failed: ${e.runtimeType}');
    }
  }

  /// Noticeable press — long-press / hold arming.
  static Future<void> medium() async {
    if (!_canBuzz) return;
    try {
      await HapticFeedback.mediumImpact();
    } catch (e) {
      debugPrint('app_haptics_medium_failed: ${e.runtimeType}');
    }
  }

  /// Stronger pulse — destructive confirm / delete committed.
  static Future<void> heavy() async {
    if (!_canBuzz) return;
    try {
      await HapticFeedback.heavyImpact();
    } catch (e) {
      debugPrint('app_haptics_heavy_failed: ${e.runtimeType}');
    }
  }

  /// Discrete picker / segment tick.
  static Future<void> selection() async {
    if (!_canBuzz) return;
    try {
      await HapticFeedback.selectionClick();
    } catch (e) {
      debugPrint('app_haptics_selection_failed: ${e.runtimeType}');
    }
  }

  /// Soft success after a saved action.
  static Future<void> success() async {
    if (!_canBuzz) return;
    try {
      await HapticFeedback.lightImpact();
    } catch (e) {
      debugPrint('app_haptics_success_failed: ${e.runtimeType}');
    }
  }

  /// Warning / error buzz.
  static Future<void> warning() async {
    if (!_canBuzz) return;
    try {
      await HapticFeedback.vibrate();
    } catch (e) {
      debugPrint('app_haptics_warning_failed: ${e.runtimeType}');
    }
  }
}
