import 'package:flutter/foundation.dart';

/// Workspace peer section for bottom bar + deep links.
enum WorkspaceSection { calendar, notes, documents, goals }

/// Pending deep-link into a Workspace section (AdminFocus pattern).
abstract final class WorkspaceFocus {
  static final ValueNotifier<WorkspaceSection?> pending =
      ValueNotifier<WorkspaceSection?>(null);

  static void request(WorkspaceSection section) {
    pending.value = section;
  }

  static WorkspaceSection? take() {
    final next = pending.value;
    pending.value = null;
    return next;
  }
}
