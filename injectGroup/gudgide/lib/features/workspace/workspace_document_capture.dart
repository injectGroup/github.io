import 'package:flutter/foundation.dart';
import 'package:gudgide/features/workspace/workspace_document_capture_scan.dart'
    if (dart.library.html) 'workspace_document_capture_scan_stub.dart';
import 'package:image_picker/image_picker.dart';

/// How the member captured a document image.
enum WorkspaceDocCaptureKind { scan, camera, gallery }

/// Result of a capture step before refine / upload.
class WorkspaceDocCaptureResult {
  const WorkspaceDocCaptureResult({
    required this.bytes,
    required this.fileName,
    required this.kind,
    this.contentType = 'image/jpeg',
  });

  final Uint8List bytes;
  final String fileName;
  final WorkspaceDocCaptureKind kind;
  final String contentType;
}

/// Google-style document capture where the platform allows it.
///
/// Android: ML Kit Document Scanner (edge detect, crop, filters).
/// Elsewhere (or ML Kit cancel): camera capture; caller opens refine UI.
abstract final class WorkspaceDocumentCapture {
  static bool get supportsNativeScan =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// True when Scan should appear in the sheet (every platform — native or
  /// camera → refine).
  static bool get offersScan => true;

  static Future<WorkspaceDocCaptureResult?> scanDocument() async {
    if (supportsNativeScan) {
      final native = await scanDocumentNative();
      if (native != null) return native;
    }
    // Why: iOS / web / cancelled Play Services still need a scan path that
    // lands in the Drive-style refine editor.
    final picked = await pickImage(ImageSource.camera);
    if (picked == null) return null;
    return WorkspaceDocCaptureResult(
      bytes: picked.bytes,
      fileName: picked.fileName,
      kind: WorkspaceDocCaptureKind.scan,
      contentType: picked.contentType,
    );
  }

  static Future<WorkspaceDocCaptureResult?> pickImage(ImageSource source) async {
    final picked = await ImagePicker().pickImage(
      source: source,
      maxWidth: 2400,
      imageQuality: 92,
    );
    if (picked == null) return null;
    final bytes = await picked.readAsBytes();
    if (bytes.isEmpty) return null;
    return WorkspaceDocCaptureResult(
      bytes: bytes,
      fileName: picked.name,
      kind: source == ImageSource.camera
          ? WorkspaceDocCaptureKind.camera
          : WorkspaceDocCaptureKind.gallery,
    );
  }
}
