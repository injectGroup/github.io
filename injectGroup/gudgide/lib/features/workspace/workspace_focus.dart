import 'package:flutter/foundation.dart';

/// Workspace peer section for bottom bar + deep links.
enum WorkspaceSection { calendar, notes, documents, goals }

/// Exact Workspace landing for a deep link or notification tap.
@immutable
class WorkspaceFocusTarget {
  const WorkspaceFocusTarget({
    required this.section,
    this.calendarDay,
    this.documentId,
  });

  final WorkspaceSection section;

  /// Date-only day to select on Calendar (local civil date).
  final DateTime? calendarDay;

  /// Optional vault document to surface when opening Documents.
  final String? documentId;
}

/// Pending deep-link into a Workspace section (AdminFocus pattern).
abstract final class WorkspaceFocus {
  static final ValueNotifier<WorkspaceFocusTarget?> pending =
      ValueNotifier<WorkspaceFocusTarget?>(null);

  static void request(
    WorkspaceSection section, {
    DateTime? calendarDay,
    String? documentId,
  }) {
    pending.value = WorkspaceFocusTarget(
      section: section,
      calendarDay: calendarDay,
      documentId: documentId,
    );
  }

  static WorkspaceFocusTarget? take() {
    final next = pending.value;
    pending.value = null;
    return next;
  }
}
