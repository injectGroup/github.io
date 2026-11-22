import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';
import 'package:gudgide/features/workspace/workspace_document_capture.dart';

/// Android ML Kit Document Scanner (edge detect + refine UI from Play Services).
Future<WorkspaceDocCaptureResult?> scanDocumentNative() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
    return null;
  }
  DocumentScanner? scanner;
  try {
    scanner = DocumentScanner(
      options: DocumentScannerOptions(
        documentFormats: {DocumentFormat.jpeg},
        mode: ScannerMode.full,
        isGalleryImport: true,
        pageLimit: 1,
      ),
    );
    final result = await scanner.scanDocument();
    final images = result.images;
    if (images == null || images.isEmpty) return null;
    final path = images.first;
    final file = File(path);
    if (!await file.exists()) return null;
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) return null;
    return WorkspaceDocCaptureResult(
      bytes: bytes,
      fileName: path.split(RegExp(r'[/\\]')).last,
      kind: WorkspaceDocCaptureKind.scan,
    );
  } catch (e) {
    debugPrint('workspace_doc_scan: $e');
    return null;
  } finally {
    await scanner?.close();
  }
}
