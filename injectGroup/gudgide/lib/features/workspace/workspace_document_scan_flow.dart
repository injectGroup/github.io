import 'package:material_ui/material_ui.dart';
import 'package:gudgide/features/workspace/workspace_document_capture.dart';
import 'package:gudgide/features/workspace/workspace_document_capture_plan.dart';
import 'package:gudgide/features/workspace/workspace_document_guided_capture.dart';
import 'package:gudgide/features/workspace/workspace_document_refine_screen.dart';
import 'package:gudgide/features/workspace/workspace_document_scan_assign.dart';
import 'package:image_picker/image_picker.dart';

/// Shared Scan / photo / gallery → edit → assign flow.
abstract final class WorkspaceDocumentScanFlow {
  /// Capture then refine a single image (photo / gallery / one-page scan).
  ///
  /// PDFs from gallery/files skip refine and return the original bytes + MIME.
  static Future<WorkspaceDocCaptureResult?> captureAndEdit(
    BuildContext context, {
    required WorkspaceDocCaptureKind kind,
    required String editTitle,
  }) async {
    final pages = await captureRawPages(context, kind: kind);
    if (pages == null || pages.isEmpty || !context.mounted) return null;
    final first = pages.first;
    if (!first.isImage) {
      return first;
    }
    final refined = await WorkspaceDocumentRefineScreen.open(
      context,
      bytes: first.bytes,
      title: editTitle,
    );
    if (refined == null) return null;
    return WorkspaceDocCaptureResult(
      bytes: refined,
      fileName: _pngName(first.fileName),
      kind: first.kind,
      contentType: 'image/png',
    );
  }

  /// Capture, then assign refined pages onto consecutive [targets] from
  /// [startTargetIndex]. Member can rematch each scan manually.
  ///
  /// When [plan] is multi-step (or derived from dual-side / passport targets),
  /// uses [WorkspaceDocumentGuidedCapture] for Front/Back and ordered coaching.
  ///
  /// Non-image files (PDF) assign the raw file to the first target only.
  static Future<List<WorkspaceScanAssignment>?> captureAssignAndEdit(
    BuildContext context, {
    required WorkspaceDocCaptureKind kind,
    required List<WorkspaceScanTargetSlot> targets,
    int startTargetIndex = 0,
    String editTitle = 'Assign scans',
    DocumentCapturePlan? plan,
    bool forceGuided = false,
  }) async {
    if (targets.isEmpty) return null;

    // Why: only guide when the caller passed a plan, forced it, or the targets
    // are a real book/card (pageIndex on every slot) — not a Documents vault
    // peer dump of unrelated checklist rows.
    final bookTargets = _targetsLookOrderedBook(targets);
    final dualFace = targets.length == 2 && _labelsLookFrontBack(targets);
    final shouldGuide = forceGuided ||
        (plan != null && plan.isMultiStep) ||
        bookTargets ||
        dualFace;

    if (shouldGuide) {
      final effectivePlan = plan ??
          DocumentCapturePlan.fromTargets(
            targets,
            documentTitle: editTitle,
            startIndex: startTargetIndex,
            forceFrontBackCopy: dualFace,
          );
      return WorkspaceDocumentGuidedCapture.run(
        context,
        kind: kind,
        plan: effectivePlan,
      );
    }

    final pages = await captureRawPages(context, kind: kind);
    if (pages == null || pages.isEmpty || !context.mounted) return null;

    final first = pages.first;
    if (!first.isImage) {
      final slot = targets[startTargetIndex.clamp(0, targets.length - 1)];
      return [
        WorkspaceScanAssignment(
          slot: slot,
          bytes: first.bytes,
          fileName: first.fileName,
          contentType: first.contentType,
        ),
      ];
    }

    // Single capture + single opened slot: refine then assign without sheet.
    if (pages.length == 1 && targets.length == 1) {
      final refined = await WorkspaceDocumentRefineScreen.open(
        context,
        bytes: pages.first.bytes,
        title: editTitle,
      );
      if (refined == null) return null;
      return [
        WorkspaceScanAssignment(
          slot: targets.first,
          bytes: refined,
          fileName: _pngName(pages.first.fileName),
          contentType: 'image/png',
        ),
      ];
    }

    final imageBytes = [for (final p in pages) p.bytes];
    final assigned = await WorkspaceDocumentScanAssignScreen.open(
      context,
      scans: imageBytes,
      targets: targets,
      startTargetIndex: startTargetIndex,
      title: editTitle,
    );
    if (assigned == null) return null;
    return [
      for (final a in assigned)
        WorkspaceScanAssignment(
          slot: a.slot,
          bytes: a.bytes,
          fileName: a.fileName ?? _pngName('scan.png'),
          contentType: a.contentType ?? 'image/png',
        ),
    ];
  }

  /// Guided capture with an explicit [plan] (Front/Back, passport sequence).
  static Future<List<WorkspaceScanAssignment>?> captureWithPlan(
    BuildContext context, {
    required WorkspaceDocCaptureKind kind,
    required DocumentCapturePlan plan,
  }) {
    return WorkspaceDocumentGuidedCapture.run(
      context,
      kind: kind,
      plan: plan,
    );
  }

  /// Low-level capture without refine/assign — used by guided steps.
  static Future<List<WorkspaceDocCaptureResult>?> captureRawPages(
    BuildContext context, {
    required WorkspaceDocCaptureKind kind,
    int pageLimit = 20,
  }) async {
    if (kind == WorkspaceDocCaptureKind.scan) {
      if (WorkspaceDocumentCapture.supportsNativeScan) {
        final pages = await WorkspaceDocumentCapture.scanDocumentPages(
          pageLimit: pageLimit,
        );
        if (pages.isEmpty) return null;
        return pages;
      }
      final fallback = await WorkspaceDocumentCapture.pickImage(
        ImageSource.camera,
      );
      if (fallback == null) return null;
      return [fallback];
    }

    if (kind == WorkspaceDocCaptureKind.camera) {
      final captured = await WorkspaceDocumentCapture.pickImage(
        ImageSource.camera,
      );
      if (captured == null) return null;
      return [captured];
    }

    if (kind == WorkspaceDocCaptureKind.video) {
      final captured = await WorkspaceDocumentCapture.pickVideo();
      if (captured == null) return null;
      return [captured];
    }

    if (kind == WorkspaceDocCaptureKind.document) {
      final captured = await WorkspaceDocumentCapture.pickDocumentFile();
      if (captured == null) return null;
      return [captured];
    }

    // Gallery: Images + Video only (PDFs/docs use Attach document).
    final captured = await WorkspaceDocumentCapture.pickGalleryMedia();
    if (captured == null) return null;
    return [captured];
  }

  static String _pngName(String original) {
    final base = original.contains('.')
        ? original.substring(0, original.lastIndexOf('.'))
        : original;
    final safe = base.trim().isEmpty ? 'document' : base.trim();
    return '${safe}_refined.png';
  }

  /// Passport / ID book targets have pageIndex; vault peer dumps usually do not.
  static bool _targetsLookOrderedBook(List<WorkspaceScanTargetSlot> targets) {
    if (targets.length < 2) return false;
    var withPage = 0;
    for (final t in targets) {
      if (t.pageIndex != null) withPage++;
    }
    return withPage >= 2 && withPage == targets.length;
  }

  static bool _labelsLookFrontBack(List<WorkspaceScanTargetSlot> targets) {
    if (targets.length != 2) return false;
    final a = targets[0].label.trim().toLowerCase();
    final b = targets[1].label.trim().toLowerCase();
    return a.contains('front') && b.contains('back');
  }
}
