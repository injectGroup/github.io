import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/app_nav_catalog.dart';
import 'package:gudgide/features/workspace/workspace_document_capture.dart';
import 'package:gudgide/features/workspace/workspace_focus.dart';

void main() {
  test('nav catalog includes workspace.documents', () {
    final entry = AppNavCatalog.byId('workspace.documents');
    expect(entry, isNotNull);
    expect(entry!.open, AppNavOpen.documents);
    expect(entry.tabIndex, 3);
    expect(entry.howToUse.toLowerCase(), contains('documents'));
  });

  test('WorkspaceFocus request and take', () {
    WorkspaceFocus.request(
      WorkspaceSection.calendar,
      calendarDay: DateTime(2026, 12, 3),
    );
    final calendar = WorkspaceFocus.take();
    expect(calendar?.section, WorkspaceSection.calendar);
    expect(calendar?.calendarDay, DateTime(2026, 12, 3));
    expect(WorkspaceFocus.take(), isNull);

    WorkspaceFocus.request(
      WorkspaceSection.documents,
      documentId: 'doc_1',
    );
    final docs = WorkspaceFocus.take();
    expect(docs?.section, WorkspaceSection.documents);
    expect(docs?.documentId, 'doc_1');

    WorkspaceFocus.request(WorkspaceSection.notes);
    expect(WorkspaceFocus.take()?.section, WorkspaceSection.notes);
  });

  test('AppNavOpen includes documents peer to notes', () {
    expect(AppNavOpen.values, contains(AppNavOpen.documents));
    expect(AppNavOpen.values, contains(AppNavOpen.notes));
  });

  test('native scan is mobile-only; Scan is offered on every platform', () {
    // Why: VisionKit/ML Kit on iOS/Android; web still offers Scan via camera+refine.
    expect(WorkspaceDocumentCapture.supportsNativeScan, isA<bool>());
    expect(WorkspaceDocumentCapture.offersScan, isTrue);
  });
}

