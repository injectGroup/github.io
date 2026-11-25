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

/// Google Drive–style document capture.
///
/// **Scan document** (iOS/Android): native live scanner — edge detect, auto
/// capture, multi-page (VisionKit / ML Kit). Not the plain system camera.
/// **Take photo** / **gallery**: ImagePicker, then in-app refine.
/// Web: Scan is unavailable natively; callers may offer camera + refine.
abstract final class WorkspaceDocumentCapture {
  /// Native Drive-style scanner (VisionKit iOS / ML Kit Android).
  static bool get supportsNativeScan =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Show Scan in the sheet (native on mobile; web uses camera+refine fallback).
  static bool get offersScan => true;

  /// Multi-page native scan. Empty list = cancel / unavailable.
  ///
  /// Does **not** open ImagePicker — that is [pickImage] for Take photo.
  static Future<List<WorkspaceDocCaptureResult>> scanDocumentPages({
    int pageLimit = 20,
  }) =>
      scanDocumentPagesNative(pageLimit: pageLimit);

  /// First page only — prefer [scanDocumentPages] when multi-page review is used.
  static Future<WorkspaceDocCaptureResult?> scanDocument() async {
    final pages = await scanDocumentPages();
    if (pages.isEmpty) return null;
    return pages.first;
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
