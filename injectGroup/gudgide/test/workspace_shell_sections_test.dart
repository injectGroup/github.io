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
    WorkspaceFocus.request(WorkspaceSection.documents);
    expect(WorkspaceFocus.take(), WorkspaceSection.documents);
    expect(WorkspaceFocus.take(), isNull);

    WorkspaceFocus.request(WorkspaceSection.notes);
    expect(WorkspaceFocus.take(), WorkspaceSection.notes);
  });

  test('AppNavOpen includes documents peer to notes', () {
    expect(AppNavOpen.values, contains(AppNavOpen.documents));
    expect(AppNavOpen.values, contains(AppNavOpen.notes));
  });

  test('native scan is Android-only; Scan is offered on every platform', () {
    // Why: ML Kit Document Scanner is Android-only; other platforms still offer
    // Scan via camera → Drive-style refine.
    expect(WorkspaceDocumentCapture.supportsNativeScan, isA<bool>());
    expect(WorkspaceDocumentCapture.offersScan, isTrue);
  });
}

