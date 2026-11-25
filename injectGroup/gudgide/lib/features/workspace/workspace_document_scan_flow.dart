import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:gudgide/features/workspace/workspace_document_capture.dart';
import 'package:gudgide/features/workspace/workspace_document_refine_screen.dart';
import 'package:gudgide/features/workspace/workspace_document_scan_review_screen.dart';
import 'package:image_picker/image_picker.dart';

/// Shared Scan / photo / gallery → edit flow matching Google Drive behaviour.
abstract final class WorkspaceDocumentScanFlow {
  /// Runs capture for [kind], then review/refine. Returns refined PNG/JPEG bytes.
  static Future<Uint8List?> captureAndEdit(
    BuildContext context, {
    required WorkspaceDocCaptureKind kind,
    required String editTitle,
  }) async {
    if (kind == WorkspaceDocCaptureKind.scan) {
      if (WorkspaceDocumentCapture.supportsNativeScan) {
        final pages = await WorkspaceDocumentCapture.scanDocumentPages();
        if (pages.isEmpty || !context.mounted) return null;
        return WorkspaceDocumentScanReviewScreen.open(
          context,
          pages: pages,
          title: editTitle,
        );
      }
      // Web / desktop: no VisionKit — single camera frame then refine.
      final fallback = await WorkspaceDocumentCapture.pickImage(
        ImageSource.camera,
      );
      if (fallback == null || !context.mounted) return null;
      return WorkspaceDocumentRefineScreen.open(
        context,
        bytes: fallback.bytes,
        title: editTitle,
      );
    }

    final captured = await WorkspaceDocumentCapture.pickImage(
      kind == WorkspaceDocCaptureKind.camera
          ? ImageSource.camera
          : ImageSource.gallery,
    );
    if (captured == null || !context.mounted) return null;
    return WorkspaceDocumentRefineScreen.open(
      context,
      bytes: captured.bytes,
      title: editTitle,
    );
  }
}
