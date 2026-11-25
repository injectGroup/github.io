import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:gudgide/features/workspace/workspace_document_capture.dart';
import 'package:gudgide/features/workspace/workspace_document_refine_screen.dart';
import 'package:gudgide/features/workspace/workspace_document_scan_assign.dart';
import 'package:image_picker/image_picker.dart';

/// Shared Scan / photo / gallery → edit → assign flow.
abstract final class WorkspaceDocumentScanFlow {
  /// Capture then refine a single image (photo / gallery / one-page scan).
  static Future<Uint8List?> captureAndEdit(
    BuildContext context, {
    required WorkspaceDocCaptureKind kind,
    required String editTitle,
  }) async {
    final pages = await _capturePages(context, kind: kind);
    if (pages == null || pages.isEmpty || !context.mounted) return null;
    if (pages.length == 1) {
      return WorkspaceDocumentRefineScreen.open(
        context,
        bytes: pages.first,
        title: editTitle,
      );
    }
    // Multi-page without targets: refine first page (legacy single-slot callers).
    return WorkspaceDocumentRefineScreen.open(
      context,
      bytes: pages.first,
      title: editTitle,
    );
  }

  /// Capture, then assign refined pages onto consecutive [targets] from
  /// [startTargetIndex]. Member can rematch each scan manually.
  static Future<List<WorkspaceScanAssignment>?> captureAssignAndEdit(
    BuildContext context, {
    required WorkspaceDocCaptureKind kind,
    required List<WorkspaceScanTargetSlot> targets,
    int startTargetIndex = 0,
    String editTitle = 'Assign scans',
  }) async {
    if (targets.isEmpty) return null;
    final pages = await _capturePages(context, kind: kind);
    if (pages == null || pages.isEmpty || !context.mounted) return null;

    // Single capture + single opened slot: refine then assign without sheet.
    if (pages.length == 1 && targets.length == 1) {
      final refined = await WorkspaceDocumentRefineScreen.open(
        context,
        bytes: pages.first,
        title: editTitle,
      );
      if (refined == null) return null;
      return [
        WorkspaceScanAssignment(slot: targets.first, bytes: refined),
      ];
    }

    return WorkspaceDocumentScanAssignScreen.open(
      context,
      scans: pages,
      targets: targets,
      startTargetIndex: startTargetIndex,
      title: editTitle,
    );
  }

  static Future<List<Uint8List>?> _capturePages(
    BuildContext context, {
    required WorkspaceDocCaptureKind kind,
  }) async {
    if (kind == WorkspaceDocCaptureKind.scan) {
      if (WorkspaceDocumentCapture.supportsNativeScan) {
        final pages = await WorkspaceDocumentCapture.scanDocumentPages();
        if (pages.isEmpty) return null;
        return [for (final p in pages) p.bytes];
      }
      final fallback = await WorkspaceDocumentCapture.pickImage(
        ImageSource.camera,
      );
      if (fallback == null) return null;
      return [fallback.bytes];
    }

    final captured = await WorkspaceDocumentCapture.pickImage(
      kind == WorkspaceDocCaptureKind.camera
          ? ImageSource.camera
          : ImageSource.gallery,
    );
    if (captured == null) return null;
    return [captured.bytes];
  }
}
