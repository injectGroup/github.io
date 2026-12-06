import 'dart:async';

import 'package:flutter/foundation.dart';

/// Visual kind for under-element success / error / info / loading notices.
enum InlineNoticeKind { success, error, info, loading }

/// One notice bound to a UI [slotId] (e.g. phone editor, NIN field).
class InlineNotice {
  const InlineNotice({
    required this.id,
    required this.slotId,
    required this.kind,
    required this.message,
    required this.createdAt,
  });

  final String id;
  final String slotId;
  final InlineNoticeKind kind;
  final String message;
  final DateTime createdAt;
}

/// Central manager for under-element success/error notices.
///
/// Why: editors shared the same confirm UX; one place owns style lifecycle
/// (show, auto-dismiss, close) so screens only pick a [slotId].
class InlineNoticeManager extends ChangeNotifier {
  InlineNoticeManager._();

  static final InlineNoticeManager instance = InlineNoticeManager._();

  // Why: Material 3 snackbars allow 4–10s auto-dismiss; 10s is the published
  // max (MDC timeoutMs clamps to 10s). Banner X dismisses earlier.
  static const Duration defaultAutoDismiss = Duration(seconds: 10);

  final Map<String, InlineNotice> _bySlot = {};
  final Map<String, Timer> _timers = {};
  int _seq = 0;

  InlineNotice? noticeFor(String slotId) => _bySlot[slotId];

  /// Show a notice under [slotId]. Replaces any existing notice in that slot.
  void show({
    required String slotId,
    required InlineNoticeKind kind,
    required String message,
    Duration? autoDismiss,
  }) {
    _timers.remove(slotId)?.cancel();
    final id = 'notice-${++_seq}';
    _bySlot[slotId] = InlineNotice(
      id: id,
      slotId: slotId,
      kind: kind,
      message: message,
      createdAt: DateTime.now(),
    );
    notifyListeners();

    // Why: loading stays until the next show/clear; success/error auto-hide.
    final dismissAfter = autoDismiss ??
        (kind == InlineNoticeKind.loading ? null : defaultAutoDismiss);
    if (dismissAfter != null) {
      _timers[slotId] = Timer(dismissAfter, () {
        final current = _bySlot[slotId];
        if (current?.id == id) clear(slotId);
      });
    }
  }

  void success(String slotId, String message, {Duration? autoDismiss}) => show(
        slotId: slotId,
        kind: InlineNoticeKind.success,
        message: message,
        autoDismiss: autoDismiss,
      );

  void error(String slotId, String message, {Duration? autoDismiss}) => show(
        slotId: slotId,
        kind: InlineNoticeKind.error,
        message: message,
        autoDismiss: autoDismiss,
      );

  void info(String slotId, String message, {Duration? autoDismiss}) => show(
        slotId: slotId,
        kind: InlineNoticeKind.info,
        message: message,
        autoDismiss: autoDismiss,
      );

  void loading(String slotId, String message) => show(
        slotId: slotId,
        kind: InlineNoticeKind.loading,
        message: message,
        autoDismiss: null,
      );

  void clear(String slotId) {
    _timers.remove(slotId)?.cancel();
    if (_bySlot.remove(slotId) != null) notifyListeners();
  }

  void clearAll() {
    for (final t in _timers.values) {
      t.cancel();
    }
    _timers.clear();
    if (_bySlot.isEmpty) return;
    _bySlot.clear();
    notifyListeners();
  }
}
