import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/features/workspace/workspace_document_capture.dart';
import 'package:gudgide/features/workspace/workspace_document_catalog.dart';
import 'package:gudgide/features/workspace/workspace_document_pickers.dart';
import 'package:gudgide/features/workspace/workspace_document_scan_flow.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';
import 'package:gudgide/services/workspace_service.dart';

/// Synthetic RAG notice after a Reply-here attach — never shown as a user bubble
/// text prefix; the sheet shows a short human line separately.
String journeyDocumentAttachedMessage({
  required String checklistItemId,
  required String title,
}) {
  return '[JOURNEY_DOCUMENT_ATTACHED] The member uploaded a file from Reply here '
      'into Workspace Documents (checklistItemId=$checklistItemId, title=$title). '
      'Checklist id is a filing slot only — never assume document kind from it. '
      'Call list_workspace_summary, then analyse_workspace_document '
      'mode=understand on the new docId (open Gemini-style read of the bytes). '
      'Use reading to tell them what the file is and advise on it. If this is '
      'the housing written-terms step and isWrittenTerms=false, still ask for '
      'the real draft AST/tenancy/offer/holding-deposit terms and do not '
      'stageComplete; if true, share Path A red-flag feedback. Never invent a '
      'review without the vault file. Do not tell them to leave chat for Documents.';
}

/// Result of a successful attach-from-chat upload into the Documents vault.
class JourneyChatAttachResult {
  const JourneyChatAttachResult({
    required this.document,
    required this.item,
  });

  final WorkspaceDocument document;
  final WorkspaceDocCatalogItem item;

  String get confirmationLabel =>
      'Attached to Documents → ${item.title}';
}

/// Resolves the Documents checklist slot for a Journey task (mapped or null).
WorkspaceDocCatalogItem? resolveCatalogItemForJourneyTask(String journeyTaskId) {
  final checklistId = checklistIdForJourneyTask(journeyTaskId);
  if (checklistId == null) return null;
  return WorkspaceDocumentCatalog.byId(checklistId);
}

/// Attach from Journey companion chat → same vault as Workspace Documents.
///
/// Flow matches Documents: choose checklist category (or Add other + name),
/// then Upload document (scan / photo / gallery). Suggested Journey mapping is
/// highlighted only — never auto-selected.
abstract final class JourneyChatDocumentAttach {
  static Future<JourneyChatAttachResult?> promptAndUpload(
    BuildContext context, {
    required SessionState session,
    required String journeyTaskId,
    WorkspaceService? workspaceService,
  }) async {
    final service = workspaceService ?? WorkspaceService();
    final suggestedId = checklistIdForJourneyTask(journeyTaskId);

    final item = await WorkspaceDocumentPickers.promptDestination(
      context,
      session: session,
      suggestedItemId: suggestedId,
      initialCustomCategory: defaultSegmentForPathway(session.pathway),
    );
    if (item == null || !context.mounted) return null;

    final captureKind = await WorkspaceDocumentPickers.promptCaptureKind(
      context,
    );
    if (captureKind == null || !context.mounted) return null;

    final kind = switch (captureKind) {
      'scan' => WorkspaceDocCaptureKind.scan,
      'camera' => WorkspaceDocCaptureKind.camera,
      _ => WorkspaceDocCaptureKind.gallery,
    };

    final captured = await WorkspaceDocumentScanFlow.captureAndEdit(
      context,
      kind: kind,
      editTitle: 'Edit ${item.title}',
    );
    if (captured == null || captured.bytes.isEmpty || !context.mounted) {
      return null;
    }

    final doc = await service.uploadDocument(
      item: item,
      bytes: captured.bytes,
      fileName: captured.fileName,
      contentType: captured.contentType,
      session: session,
    );
    return JourneyChatAttachResult(document: doc, item: item);
  }
}
