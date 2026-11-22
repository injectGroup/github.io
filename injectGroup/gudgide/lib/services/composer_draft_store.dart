import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Local unfinished composer text that survives app exit and widget dispose.
///
/// Why: chat and Journey Reply here live only in [TextEditingController] memory
/// today; members lose mid-thought drafts when they background or leave a
/// screen. Secrets (passwords, MFA) must never use this store.
class ComposerDraftStore {
  const ComposerDraftStore._();

  static const _prefix = 'composer_draft_v1:';

  static String keyAiChat() => '${_prefix}chat_ai';

  static String keyChatRoom(String roomId) => '${_prefix}chat_room:$roomId';

  static String keyJourneyReply(String taskId) =>
      '${_prefix}journey_reply:$taskId';

  static String keyWorkspaceDay(String dayKey) =>
      '${_prefix}workspace_day:$dayKey';

  /// Restored draft text, or empty when nothing was saved.
  static Future<String> load(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(key) ?? '';
    } catch (e) {
      // Why: storage failure must never block opening a composer.
      debugPrint('composer_draft_load_failed key=$key: ${e.runtimeType}');
      return '';
    }
  }

  /// Persists [text], or removes the key when empty (intentional clear).
  static Future<void> save(String key, String text) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (text.isEmpty) {
        await prefs.remove(key);
      } else {
        await prefs.setString(key, text);
      }
    } catch (e) {
      debugPrint('composer_draft_save_failed key=$key: ${e.runtimeType}');
    }
  }

  /// Convenience: drop a draft after a successful send.
  static Future<void> clear(String key) => save(key, '');
}
