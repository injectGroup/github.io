import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists the member's last shell tab across cold starts.
///
/// Why: AppShell used to always reopen on Chat (index 0). Returning members
/// expect to land where they left (Discover / Journey / Workspace / Profile).
class ShellTabStore {
  const ShellTabStore._();

  static const _key = 'shell_selected_tab_v1';

  /// Last selected tab index, or `0` when nothing was saved / read failed.
  static Future<int> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getInt(_key) ?? 0;
    } catch (e) {
      debugPrint('shell_tab_load_failed: ${e.runtimeType}');
      return 0;
    }
  }

  /// Best-effort save; storage failure must never block tab changes.
  static Future<void> save(int index) async {
    if (index < 0) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_key, index);
    } catch (e) {
      debugPrint('shell_tab_save_failed: ${e.runtimeType}');
    }
  }

  /// Forget the last tab so a new account does not inherit Workspace/Calendar.
  static Future<void> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key);
    } catch (e) {
      debugPrint('shell_tab_clear_failed: ${e.runtimeType}');
    }
  }
}
