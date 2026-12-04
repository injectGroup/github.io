import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Durable "reviewed" marks for [AiResourceSteps] checklists.
///
/// Why: checks lived only in widget memory, so leaving Journey/community chat
/// and reopening looked like no links had been reviewed. Secrets must never
/// use this store — only citation URLs / step keys.
class AiResourceStepsStore {
  const AiResourceStepsStore._();

  static const _prefix = 'ai_resource_steps_v1:';

  /// Prefs key for one AI bubble's reviewed citation keys.
  static String prefsKey(String messageId) {
    final id = messageId.trim();
    if (id.isEmpty) return '${_prefix}unknown';
    // Why: long Journey cite fingerprints must stay under typical prefs limits.
    if (id.length <= 160) return '$_prefix$id';
    return '$_prefix${id.substring(0, 96)}#${_stableHash(id)}';
  }

  /// Stable scope for a Journey companion bubble with the same resource list.
  ///
  /// Why: list index shifts when opening beats are healed; citation URLs do not.
  static String journeyMessageId({
    required String taskId,
    required List<Map<String, String>> citations,
  }) {
    final urls = <String>[
      for (final c in citations) (c['url'] ?? '').trim(),
    ].where((u) => u.isNotEmpty);
    final fingerprint = urls.join('\u001e');
    final task = taskId.trim().isEmpty ? 'task' : taskId.trim();
    if (fingerprint.isEmpty) return 'journey:$task:empty';
    return 'journey:$task:$fingerprint';
  }

  /// Stable scope for a Journey bring-pack / docs checklist bubble.
  ///
  /// Why: separate from citation URLs so doc ticks do not collide with Resources.
  static String journeyChecklistMessageId({
    required String taskId,
    required List<String> items,
  }) {
    final labels = <String>[
      for (final raw in items) raw.trim(),
    ].where((s) => s.isNotEmpty);
    final fingerprint = labels.join('\u001e');
    final task = taskId.trim().isEmpty ? 'task' : taskId.trim();
    if (fingerprint.isEmpty) return 'journey-checklist:$task:empty';
    return 'journey-checklist:$task:$fingerprint';
  }

  /// Reviewed citation keys for [messageId], or empty on miss / storage failure.
  static Future<Set<String>> load(String messageId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(prefsKey(messageId)) ?? const <String>[];
      return list.toSet();
    } catch (e) {
      debugPrint(
        'ai_resource_steps_load_failed messageId=$messageId: ${e.runtimeType}',
      );
      return <String>{};
    }
  }

  /// Persists [done] keys, or removes the entry when empty (intentional clear).
  static Future<void> save(String messageId, Set<String> done) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = prefsKey(messageId);
      if (done.isEmpty) {
        await prefs.remove(key);
      } else {
        await prefs.setStringList(key, done.toList(growable: false));
      }
    } catch (e) {
      debugPrint(
        'ai_resource_steps_save_failed messageId=$messageId: ${e.runtimeType}',
      );
    }
  }

  /// FNV-1a 32-bit — stable across runs (unlike [Object.hash] / [String.hashCode]).
  static int _stableHash(String input) {
    var hash = 0x811c9dc5;
    for (final unit in input.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return hash;
  }
}
