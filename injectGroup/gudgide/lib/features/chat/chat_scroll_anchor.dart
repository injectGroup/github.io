import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Remembers where the member stopped reading in each chat room.
///
/// The anchor is the id of the top-most message on screen, or null when they
/// were at the newest messages (then the room reopens at the bottom). A message
/// id survives new messages arriving, which a raw scroll offset would not.
class ChatScrollAnchor {
  const ChatScrollAnchor._();

  static String _key(String roomId) => 'chat_scroll_anchor_v1:$roomId';

  /// Saved message id for [roomId]; null means "open at the newest messages".
  static Future<String?> load(String roomId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_key(roomId));
    } catch (e) {
      // Why: a storage failure must never block opening the room.
      debugPrint('chat_anchor_load_failed room=$roomId: ${e.runtimeType}');
      return null;
    }
  }

  /// Stores [messageId], or clears the anchor when null (at the bottom).
  static Future<void> save(String roomId, String? messageId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (messageId == null) {
        await prefs.remove(_key(roomId));
      } else {
        await prefs.setString(_key(roomId), messageId);
      }
    } catch (e) {
      debugPrint('chat_anchor_save_failed room=$roomId: ${e.runtimeType}');
    }
  }
}

/// The saved anchor when that message is still in the loaded page, else null
/// (the room then opens at the newest messages).
///
/// Why: only the newest page is loaded on open, so an anchor from far back in
/// history cannot be shown without a gap in the thread.
String? restorableAnchor(String? saved, Iterable<String> loadedMessageIds) {
  if (saved == null) return null;
  return loadedMessageIds.contains(saved) ? saved : null;
}
