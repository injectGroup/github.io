import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:gudgide/features/workspace/workspace_document_capture_scan.dart'
    if (dart.library.html) 'workspace_document_capture_scan_stub.dart';
import 'package:gudgide/features/workspace/workspace_document_purpose.dart';
import 'package:image_picker/image_picker.dart';

/// How the member captured a document image or file.
enum WorkspaceDocCaptureKind { scan, camera, gallery, video, document }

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

  bool get isImage => contentType.toLowerCase().startsWith('image/');
  bool get isPdf =>
      contentType.toLowerCase().contains('pdf') ||
      fileName.toLowerCase().endsWith('.pdf');
  bool get isVideo =>
      contentType.toLowerCase().startsWith('video/') ||
      fileName.toLowerCase().endsWith('.mp4') ||
      fileName.toLowerCase().endsWith('.mov') ||
      fileName.toLowerCase().endsWith('.webm') ||
      fileName.toLowerCase().endsWith('.m4v');
}

/// Maps Upload-sheet choice ids to [WorkspaceDocCaptureKind].
WorkspaceDocCaptureKind workspaceDocCaptureKindFromChoice(String choice) {
  return switch (choice) {
    'scan' => WorkspaceDocCaptureKind.scan,
    'camera' => WorkspaceDocCaptureKind.camera,
    'video' => WorkspaceDocCaptureKind.video,
    'document' => WorkspaceDocCaptureKind.document,
    _ => WorkspaceDocCaptureKind.gallery,
  };
}

/// Guess MIME from a file name when the platform omits [XFile.mimeType].
String guessDocumentContentType(String fileName, {String? mimeType}) {
  final mime = mimeType?.trim();
  if (mime != null && mime.isNotEmpty) return mime;
  final lower = fileName.toLowerCase();
  if (lower.endsWith('.pdf')) return 'application/pdf';
  if (lower.endsWith('.png')) return 'image/png';
  if (lower.endsWith('.webp')) return 'image/webp';
  if (lower.endsWith('.heic') || lower.endsWith('.heif')) {
    return 'image/heic';
  }
  if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) {
    return 'image/jpeg';
  }
  if (lower.endsWith('.mp4') || lower.endsWith('.m4v')) return 'video/mp4';
  if (lower.endsWith('.mov')) return 'video/quicktime';
  if (lower.endsWith('.webm')) return 'video/webm';
  if (lower.endsWith('.doc')) return 'application/msword';
  if (lower.endsWith('.docx')) {
    return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
  }
  if (lower.endsWith('.rtf')) return 'application/rtf';
  if (lower.endsWith('.txt')) return 'text/plain';
  if (lower.endsWith('.odt')) return 'application/vnd.oasis.opendocument.text';
  if (lower.endsWith('.xls')) return 'application/vnd.ms-excel';
  if (lower.endsWith('.xlsx')) {
    return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
  }
  if (lower.endsWith('.csv')) return 'text/csv';
  if (lower.endsWith('.ppt')) return 'application/vnd.ms-powerpoint';
  if (lower.endsWith('.pptx')) {
    return 'application/vnd.openxmlformats-officedocument.presentationml.presentation';
  }
  return 'application/octet-stream';
}

/// Google Drive–style document capture.
///
/// **Scan document** (iOS/Android): native live scanner — edge detect, auto
/// capture, multi-page (VisionKit / ML Kit). Not the plain system camera.
/// **Take photo**: ImagePicker camera, then in-app refine.
/// **Record video**: short clip (≤ [kWorkspaceDocMaxVideoDuration]).
/// **Choose from gallery**: [file_selector] Images + Video only.
/// **Attach document**: [file_selector] PDF and common office formats.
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
      contentType: guessDocumentContentType(
        picked.name,
        mimeType: picked.mimeType,
      ),
    );
  }

  /// Short camera video (inventory / evidence clips the guide may ask for).
  static Future<WorkspaceDocCaptureResult?> pickVideo({
    ImageSource source = ImageSource.camera,
  }) async {
    // Why: web / denied camera often surfaces as opaque Bad state; map to a
    // short message callers can show in a SnackBar without leaking stack noise.
    late final XFile? picked;
    try {
      picked = await ImagePicker().pickVideo(
        source: source,
        maxDuration: kWorkspaceDocMaxVideoDuration,
      );
    } catch (_) {
      throw StateError(
        'Could not open the camera for video. Check camera permission, '
        'or Choose from gallery for an existing clip.',
      );
    }
    if (picked == null) return null;
    final bytes = await picked.readAsBytes();
    if (bytes.isEmpty) return null;
    if (bytes.lengthInBytes > kWorkspaceDocMaxUploadBytes) {
      throw StateError(
        'That clip is too large — keep it under about 9 MB '
        '(≤${kWorkspaceDocMaxVideoDuration.inSeconds}s).',
      );
    }
    return WorkspaceDocCaptureResult(
      bytes: bytes,
      fileName: picked.name,
      kind: WorkspaceDocCaptureKind.video,
      contentType: guessDocumentContentType(
        picked.name,
        mimeType: picked.mimeType,
      ),
    );
  }

  /// Gallery / Photos: Images, optionally Video — never PDFs or office files.
  ///
  /// Why: mixing PDF into the same picker forced an OS “pick a media type”
  /// step and hid documents. Use [pickDocumentFile] for PDF/docs.
  static Future<WorkspaceDocCaptureResult?> pickGalleryMedia({
    bool includeVideo = true,
  }) async {
    const images = XTypeGroup(
      label: 'Images',
      extensions: <String>['jpg', 'jpeg', 'png', 'webp', 'heic', 'heif'],
      mimeTypes: <String>['image/jpeg', 'image/png', 'image/webp', 'image/heic'],
      uniformTypeIdentifiers: <String>['public.image'],
      webWildCards: <String>['image/*'],
    );
    const videos = XTypeGroup(
      label: 'Video',
      extensions: <String>['mp4', 'mov', 'm4v', 'webm'],
      mimeTypes: <String>[
        'video/mp4',
        'video/quicktime',
        'video/x-m4v',
        'video/webm',
      ],
      uniformTypeIdentifiers: <String>['public.movie'],
      webWildCards: <String>['video/*'],
    );
    final groups = <XTypeGroup>[
      images,
      if (includeVideo) videos,
    ];
    final picked = await openFile(acceptedTypeGroups: groups);
    if (picked == null) return null;
    final bytes = await picked.readAsBytes();
    if (bytes.isEmpty) return null;
    final contentType = guessDocumentContentType(
      picked.name,
      mimeType: picked.mimeType,
    );
    final isVideo = contentType.toLowerCase().startsWith('video/') ||
        picked.name.toLowerCase().endsWith('.mp4') ||
        picked.name.toLowerCase().endsWith('.mov') ||
        picked.name.toLowerCase().endsWith('.webm') ||
        picked.name.toLowerCase().endsWith('.m4v');
    return WorkspaceDocCaptureResult(
      bytes: bytes,
      fileName: picked.name,
      kind: isVideo
          ? WorkspaceDocCaptureKind.video
          : WorkspaceDocCaptureKind.gallery,
      contentType: contentType,
    );
  }

  /// Files / Downloads: PDF and common office document formats.
  static Future<WorkspaceDocCaptureResult?> pickDocumentFile() async {
    const documents = XTypeGroup(
      label: 'Documents',
      extensions: <String>[
        'pdf',
        'doc',
        'docx',
        'rtf',
        'txt',
        'odt',
        'xls',
        'xlsx',
        'csv',
        'ppt',
        'pptx',
      ],
      mimeTypes: <String>[
        'application/pdf',
        'application/msword',
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        'application/rtf',
        'text/plain',
        'application/vnd.oasis.opendocument.text',
        'application/vnd.ms-excel',
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        'text/csv',
        'application/vnd.ms-powerpoint',
        'application/vnd.openxmlformats-officedocument.presentationml.presentation',
      ],
      uniformTypeIdentifiers: <String>[
        'com.adobe.pdf',
        'public.rtf',
        'public.plain-text',
        'com.microsoft.word.doc',
        'org.openxmlformats.wordprocessingml.document',
        'com.microsoft.excel.xls',
        'org.openxmlformats.spreadsheetml.sheet',
        'com.microsoft.powerpoint.ppt',
        'org.openxmlformats.presentationml.presentation',
        'public.comma-separated-values-text',
      ],
      webWildCards: <String>[
        '.pdf',
        '.doc',
        '.docx',
        '.rtf',
        '.txt',
        '.odt',
        '.xls',
        '.xlsx',
        '.csv',
        '.ppt',
        '.pptx',
      ],
    );
    final picked = await openFile(
      acceptedTypeGroups: <XTypeGroup>[documents],
    );
    if (picked == null) return null;
    final bytes = await picked.readAsBytes();
    if (bytes.isEmpty) return null;
    return WorkspaceDocCaptureResult(
      bytes: bytes,
      fileName: picked.name,
      kind: WorkspaceDocCaptureKind.document,
      contentType: guessDocumentContentType(
        picked.name,
        mimeType: picked.mimeType,
      ),
    );
  }

  /// Legacy alias — gallery media only (PDF moved to [pickDocumentFile]).
  static Future<WorkspaceDocCaptureResult?> pickGalleryOrDocument() =>
      pickGalleryMedia();
}
