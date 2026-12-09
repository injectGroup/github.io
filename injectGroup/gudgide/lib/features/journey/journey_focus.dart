import 'package:flutter/foundation.dart';

/// Exact Journey task to open from a notification tap.
@immutable
class JourneyFocusTarget {
  const JourneyFocusTarget({required this.taskKey});

  /// Sanitized task id (matches Functions `journey_*_{taskKey}` sourceId suffix).
  final String taskKey;
}

/// Pending Journey task open (same pattern as [ChatFocus] / [WorkspaceFocus]).
abstract final class JourneyFocus {
  static final ValueNotifier<JourneyFocusTarget?> pending =
      ValueNotifier<JourneyFocusTarget?>(null);

  static void request(String taskKey) {
    final key = taskKey.trim();
    if (key.isEmpty) return;
    pending.value = JourneyFocusTarget(taskKey: key);
  }

  static JourneyFocusTarget? take() {
    final next = pending.value;
    pending.value = null;
    return next;
  }

  static void clear() {
    pending.value = null;
  }
}

/// Mirrors Functions auditJourneyTask `taskKey` sanitization.
String sanitizeJourneyTaskKey(String raw) {
  final cleaned = raw.trim().replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
  if (cleaned.isEmpty) return 'task';
  return cleaned.length <= 80 ? cleaned : cleaned.substring(0, 80);
}

/// Strip `journey_revise_` / `journey_verified_` / `journey_freeze_` prefixes.
String? journeyTaskKeyFromSourceId(String? sourceId) {
  final src = sourceId?.trim() ?? '';
  const prefixes = [
    'journey_revise_',
    'journey_verified_',
    'journey_freeze_',
  ];
  for (final prefix in prefixes) {
    if (src.startsWith(prefix)) {
      final key = src.substring(prefix.length).trim();
      return key.isEmpty ? null : key;
    }
  }
  return null;
}
