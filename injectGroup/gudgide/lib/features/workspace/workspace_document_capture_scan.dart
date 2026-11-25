import 'dart:io';

import 'package:cunning_document_scanner/cunning_document_scanner.dart';
import 'package:flutter/foundation.dart';
import 'package:gudgide/features/workspace/workspace_document_capture.dart';

/// Native Drive-style scanner: VisionKit on iOS, ML Kit on Android.
///
/// Why: plain ImagePicker camera is Take photo — Scan must open live edge
/// detect, auto-capture, and multi-page like Google Drive.
Future<List<WorkspaceDocCaptureResult>> scanDocumentPagesNative({
  int pageLimit = 20,
}) async {
  if (kIsWeb) return const [];
  final isMobile = defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
  if (!isMobile) return const [];

  try {
    final result = await CunningDocumentScanner.scanDocuments(
      noOfPages: pageLimit.clamp(1, 100),
      // Why: Scan is the camera document flow; gallery stays a separate menu row.
      scannerSource: ScannerSource.camera,
      output: ScanOutput.images,
      androidScannerMode: AndroidScannerMode.full,
    );
    if (result == null || result.images.isEmpty) return const [];

    final pages = <WorkspaceDocCaptureResult>[];
    for (var i = 0; i < result.images.length; i++) {
      final path = result.images[i];
      final file = File(path);
      if (!await file.exists()) continue;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) continue;
      final name = path.split(RegExp(r'[/\\]')).last;
      pages.add(
        WorkspaceDocCaptureResult(
          bytes: bytes,
          fileName: name.isEmpty ? 'scan_page_$i.jpg' : name,
          kind: WorkspaceDocCaptureKind.scan,
          contentType: name.toLowerCase().endsWith('.png')
              ? 'image/png'
              : 'image/jpeg',
        ),
      );
    }
    // Why: plugin owns cache files; we copied bytes into memory for upload/edit.
    try {
      await CunningDocumentScanner.cleanCache();
    } catch (e) {
      debugPrint('workspace_doc_scan_cache: $e');
    }
    return pages;
  } on CunningDocumentScannerException catch (e) {
    debugPrint('workspace_doc_scan: ${e.code} ${e.message}');
    return const [];
  } catch (e) {
    debugPrint('workspace_doc_scan: $e');
    return const [];
  }
}
