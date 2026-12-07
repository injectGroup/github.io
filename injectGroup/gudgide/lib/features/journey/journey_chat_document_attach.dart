import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/features/workspace/workspace_document_capture.dart';
import 'package:gudgide/features/workspace/workspace_document_capture_plan.dart';
import 'package:gudgide/features/workspace/workspace_document_catalog.dart';
import 'package:gudgide/features/workspace/workspace_document_pickers.dart';
import 'package:gudgide/features/workspace/workspace_document_scan_assign.dart';
import 'package:gudgide/features/workspace/workspace_document_scan_flow.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';
import 'package:gudgide/services/workspace_service.dart';

/// Synthetic RAG notice after a Reply-here attach — never shown as a user bubble
/// text prefix; the sheet shows a short human line separately.
///
/// Why [journeyTaskId]: written-terms / isWrittenTerms ACT coaching belongs only
/// on `s3-housing-lease`. Move-in day pack (`s4-housing`) must not re-open lease
/// review just because the member attached a housing file.
String journeyDocumentAttachedMessage({
  required String checklistItemId,
  required String title,
  String? journeyTaskId,
}) {
  final taskId = (journeyTaskId ?? '').trim();
  final isWrittenTermsAct = taskId == 's3-housing-lease';
  final isMoveInPack = taskId == 's4-housing';
  final coaching = isWrittenTermsAct
      ? 'This IS the housing written-terms step. Use reading / isWrittenTerms / '
          'documentKind: if isWrittenTerms=false, still ask for the real draft '
          'AST/tenancy/offer/holding-deposit terms and do not stageComplete; if '
          'true, share Path A red-flag feedback (not legal advice; never say '
          'sign / do not sign).'
      : isMoveInPack
          ? 'This is Move-in day pack (s4-housing) — NOT the written-terms ACT. '
              'Written-terms AI review was Stage 3 s3-housing-lease. Identify the '
              'file briefly if useful, then return to inventory photos, meters, '
              'key contacts, and bills — do NOT reopen lease red-flag review or '
              'isWrittenTerms stageComplete gating.'
          : 'This is NOT the formal written-terms ACT (that is s3-housing-lease). '
              'Identify the file and advise for THIS step only — do not reopen '
              'lease red-flag review or isWrittenTerms stageComplete gating.';
  return '[JOURNEY_DOCUMENT_ATTACHED] The member uploaded a file from Reply here '
      'into Workspace Documents (checklistItemId=$checklistItemId, title=$title'
      '${taskId.isEmpty ? '' : ', journeyTaskId=$taskId'}). '
      'Checklist id is a filing slot only — never assume document kind from it. '
      'Call list_workspace_summary, then analyse_workspace_document '
      'mode=understand on the new docId (open Gemini-style read of the bytes). '
      'Use reading to tell them what the file is and advise on it. $coaching '
      'Never invent a review without the vault file. Do not tell them to leave '
      'chat for Documents.';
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

/// Attach from any chat (Journey Reply here, Lounge, Private AI) → Documents.
///
/// Flow matches Documents: choose checklist category (or Add other + name),
/// then Upload document (scan / photo / video / gallery / file). Suggested
/// Journey mapping is highlighted only when [journeyTaskId] maps — never
/// auto-selected.
abstract final class JourneyChatDocumentAttach {
  static Future<JourneyChatAttachResult?> promptAndUpload(
    BuildContext context, {
    required SessionState session,
    String? journeyTaskId,
    /// When the capture sheet was already shown (e.g. profile → video/PDF).
    String? preselectedCaptureKind,
    WorkspaceService? workspaceService,
  }) async {
    final service = workspaceService ?? WorkspaceService();
    final taskId = (journeyTaskId ?? '').trim();
    final suggestedId =
        taskId.isEmpty ? null : checklistIdForJourneyTask(taskId);

    final item = await WorkspaceDocumentPickers.promptDestination(
      context,
      session: session,
      suggestedItemId: suggestedId,
      initialCustomCategory: defaultSegmentForPathway(session.pathway),
    );
    if (item == null || !context.mounted) return null;

    final captureKind = preselectedCaptureKind ??
        await WorkspaceDocumentPickers.promptCaptureKind(context);
    if (captureKind == null || !context.mounted) return null;

    final kind = workspaceDocCaptureKindFromChoice(captureKind);

    final dualPlan = DocumentCapturePlan.forCatalogItem(item);
    if (dualPlan != null) {
      final dualTargets = [
        WorkspaceScanTargetSlot(
          id: 'vault_${item.id}_front',
          label: 'Front',
          checklistItemId: item.id,
          pageIndex: 0,
        ),
        WorkspaceScanTargetSlot(
          id: 'vault_${item.id}_back',
          label: 'Back',
          checklistItemId: '${item.id}__back',
          pageIndex: 1,
        ),
      ];
      final assignments = await WorkspaceDocumentScanFlow.captureWithPlan(
        context,
        kind: kind,
        plan: DocumentCapturePlan.frontAndBack(
          documentTitle: item.title,
          frontSlot: dualTargets[0],
          backSlot: dualTargets[1],
        ),
      );
      if (assignments == null || assignments.isEmpty || !context.mounted) {
        return null;
      }
      WorkspaceDocument? last;
      WorkspaceDocCatalogItem lastItem = item;
      for (final a in assignments) {
        final isBack = (a.slot.checklistItemId ?? '').endsWith('__back');
        final catalogItem = isBack
            ? WorkspaceDocCatalogItem(
                id: '${item.id}__back',
                title: '${item.title} (back)',
                sectionTags: item.sectionTags,
                hint: 'Back of ${item.title}',
                memberPurpose: item.memberPurpose,
                memberPurposeNote: item.memberPurposeNote,
              )
            : item;
        last = await service.uploadDocument(
          item: catalogItem,
          bytes: a.bytes,
          fileName: a.fileName ?? '${catalogItem.id}_refined.png',
          contentType: a.contentType ?? 'image/png',
          memberPurpose: catalogItem.memberPurpose,
          memberPurposeNote: catalogItem.memberPurposeNote,
          session: session,
        );
        lastItem = catalogItem;
      }
      if (last == null) return null;
      return JourneyChatAttachResult(document: last, item: lastItem);
    }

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
      memberPurpose: item.memberPurpose,
      memberPurposeNote: item.memberPurposeNote,
      session: session,
    );
    return JourneyChatAttachResult(document: doc, item: item);
  }
}
