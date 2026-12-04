import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/features/workspace/workspace_document_capture.dart';
import 'package:gudgide/features/workspace/workspace_document_catalog.dart';
import 'package:gudgide/features/workspace/workspace_document_scan_flow.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';
import 'package:gudgide/features/workspace/workspace_tall_sheet.dart';
import 'package:gudgide/services/workspace_service.dart';
import 'package:gudgide/widgets/app_icon.dart';

/// Synthetic RAG notice after a Reply-here attach — never shown as a user bubble
/// text prefix; the sheet shows a short human line separately.
String journeyDocumentAttachedMessage({
  required String checklistItemId,
  required String title,
}) {
  return '[JOURNEY_DOCUMENT_ATTACHED] The member uploaded a file from Reply here '
      'into Workspace Documents (checklistItemId=$checklistItemId, title=$title). '
      'Call list_workspace_summary. If checklistItemId=housing_lease and hasFile, '
      'offer or run lease_review when they say they are ready — never invent a '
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

/// Resolves the Documents checklist slot for a Journey task (mapped or picker).
WorkspaceDocCatalogItem? resolveCatalogItemForJourneyTask(String journeyTaskId) {
  final checklistId = checklistIdForJourneyTask(journeyTaskId);
  if (checklistId == null) return null;
  return WorkspaceDocumentCatalog.byId(checklistId);
}

/// Attach from Journey companion chat → same vault as Workspace Documents.
///
/// Why: one vault, two doors — Reply here + Documents section. Reuses scan /
/// photo / gallery + [WorkspaceService.uploadDocument]; no parallel store.
abstract final class JourneyChatDocumentAttach {
  static Future<JourneyChatAttachResult?> promptAndUpload(
    BuildContext context, {
    required SessionState session,
    required String journeyTaskId,
    WorkspaceService? workspaceService,
  }) async {
    final service = workspaceService ?? WorkspaceService();
    final mapped = resolveCatalogItemForJourneyTask(journeyTaskId);
    final item = mapped ??
        await _promptCatalogItem(
          context,
          session: session,
        );
    if (item == null || !context.mounted) return null;

    final captureKind = await _promptCaptureKind(context);
    if (captureKind == null || !context.mounted) return null;

    final kind = switch (captureKind) {
      'scan' => WorkspaceDocCaptureKind.scan,
      'camera' => WorkspaceDocCaptureKind.camera,
      _ => WorkspaceDocCaptureKind.gallery,
    };

    final bytes = await WorkspaceDocumentScanFlow.captureAndEdit(
      context,
      kind: kind,
      editTitle: 'Edit ${item.title}',
    );
    if (bytes == null || bytes.isEmpty || !context.mounted) return null;

    final doc = await service.uploadDocument(
      item: item,
      bytes: bytes,
      fileName: '${item.id}_chat.png',
      contentType: 'image/png',
      session: session,
    );
    return JourneyChatAttachResult(document: doc, item: item);
  }

  static Future<WorkspaceDocCatalogItem?> _promptCatalogItem(
    BuildContext context, {
    required SessionState session,
  }) {
    final catalog = WorkspaceDocumentCatalog.forMember(
      pathway: session.pathway,
      corridor: session.corridor,
      destinationCountry: session.destinationCountry,
    );
    return showWorkspaceTallSheet<WorkspaceDocCatalogItem>(
      context: context,
      builder: (ctx) => ListView(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 24),
        children: [
          const ListTile(
            title: Text('Save to Documents'),
            subtitle: Text(
              'This step is not linked to a checklist row — pick where the '
              'file should appear in Workspace → Documents.',
            ),
          ),
          for (final item in catalog)
            ListTile(
              leading: const AppIcon(GudgideIcon.document, size: 22),
              title: Text(item.title),
              subtitle: Text(item.hint, maxLines: 2, overflow: TextOverflow.ellipsis),
              onTap: () => Navigator.pop(ctx, item),
            ),
        ],
      ),
    );
  }

  static Future<String?> _promptCaptureKind(BuildContext context) {
    return showWorkspaceTallSheet<String>(
      context: context,
      builder: (ctx) => ListView(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 24),
        children: [
          const ListTile(
            title: Text('Upload to Documents'),
            subtitle: Text(
              'Saved into Workspace → Documents for this step — stay in chat.',
            ),
          ),
          ListTile(
            leading: const AppIcon(GudgideIcon.camera, size: 22),
            title: const Text('Scan document'),
            subtitle: Text(
              WorkspaceDocumentCapture.supportsNativeScan
                  ? 'Live edge detect, auto-capture — then edit'
                  : 'Camera then crop, colour, and edges',
            ),
            onTap: () => Navigator.pop(ctx, 'scan'),
          ),
          ListTile(
            leading: const AppIcon(GudgideIcon.camera, size: 22),
            title: const Text('Take photo'),
            subtitle: const Text('Single shot, then crop and filters'),
            onTap: () => Navigator.pop(ctx, 'camera'),
          ),
          ListTile(
            leading: const AppIcon(GudgideIcon.image, size: 22),
            title: const Text('Choose from gallery'),
            subtitle: const Text('Pick an image, then crop and filters'),
            onTap: () => Navigator.pop(ctx, 'gallery'),
          ),
        ],
      ),
    );
  }
}
