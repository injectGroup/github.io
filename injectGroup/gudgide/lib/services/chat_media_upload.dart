import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gudgide/features/workspace/workspace_document_capture.dart';
import 'package:gudgide/features/workspace/workspace_document_pickers.dart';
import 'package:gudgide/services/community_chat_service.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

/// Picks and uploads a single chat image under `users/{uid}/chatMedia/{roomId}/`.
///
/// Why: Storage ACL is owner-write; peers render via the tokenized [downloadUrl]
/// stamped on the message. Uses official [ImagePicker] quality knobs only
/// (`chatImageQualityForBytes`) — no third-party compressors.
class ChatMediaUpload {
  ChatMediaUpload({
    FirebaseAuth? auth,
    FirebaseStorage? storage,
    ImagePicker? picker,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _storage = storage ?? FirebaseStorage.instance,
        _picker = picker ?? ImagePicker();

  final FirebaseAuth _auth;
  final FirebaseStorage _storage;
  final ImagePicker _picker;
  final _uuid = const Uuid();

  /// Legacy chat-inline image upload (Storage `chatMedia/`).
  ///
  /// Prefer [JourneyChatDocumentAttach.promptAndUpload] so paperclip saves
  /// into Workspace Documents. Kept for any caller that still stamps
  /// [ChatMediaItem] on a room message.
  Future<ChatMediaItem?> promptAndUpload({
    required BuildContext context,
    required String roomId,
  }) async {
    final choice = await WorkspaceDocumentPickers.promptCaptureKind(context);
    if (choice == null || !context.mounted) return null;
    if (choice == 'scan') {
      return _uploadFromScan(roomId: roomId);
    }
    if (choice == 'camera') {
      return pickAndUpload(roomId: roomId, source: ImageSource.camera);
    }
    if (choice == 'video' || choice == 'files') {
      throw StateError(
        'Use Documents for video or PDF — open Attach again from chat to '
        'save into your Documents vault',
      );
    }
    return pickAndUpload(roomId: roomId, source: ImageSource.gallery);
  }

  /// Opens the gallery (or [source]), compresses toward &lt;150KB, uploads.
  ///
  /// Prefer [promptAndUpload] from UI so the shared options sheet shows first.
  /// Returns null when the member cancels. Throws [StateError] on auth/upload
  /// failure with a short message for SnackBars.
  Future<ChatMediaItem?> pickAndUpload({
    required String roomId,
    ImageSource source = ImageSource.gallery,
  }) async {
    // Why: start mid-quality; re-pick is not an option mid-flow without a
    // second gallery prompt, so dimensions stay modest for the soft byte cap.
    final picked = await _picker.pickImage(
      source: source,
      maxWidth: 1280,
      maxHeight: 1280,
      imageQuality: 55,
    );
    if (picked == null) return null;

    final payload = await picked.readAsBytes();
    return uploadBytes(
      roomId: roomId,
      bytes: payload,
      fileName: picked.name,
      mimeType: picked.mimeType,
    );
  }

  Future<ChatMediaItem?> _uploadFromScan({required String roomId}) async {
    List<WorkspaceDocCaptureResult> pages;
    if (WorkspaceDocumentCapture.supportsNativeScan) {
      pages = await WorkspaceDocumentCapture.scanDocumentPages(pageLimit: 1);
    } else {
      final fallback = await WorkspaceDocumentCapture.pickImage(
        ImageSource.camera,
      );
      pages = fallback == null ? const [] : [fallback];
    }
    if (pages.isEmpty) return null;
    final first = pages.first;
    if (!first.isImage) {
      throw StateError('Chat supports photos only — scan an image page');
    }
    return uploadBytes(
      roomId: roomId,
      bytes: first.bytes,
      fileName: first.fileName,
      mimeType: first.contentType,
    );
  }

  /// Uploads already-captured image bytes (shared by sheet-driven flows).
  Future<ChatMediaItem?> uploadBytes({
    required String roomId,
    required Uint8List bytes,
    String? fileName,
    String? mimeType,
  }) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw StateError('Sign in required');
    }
    final safeRoom = roomId.trim();
    if (safeRoom.isEmpty ||
        safeRoom.contains('/') ||
        safeRoom.contains('..') ||
        safeRoom.length > 120) {
      throw StateError('Invalid chat room');
    }
    if (bytes.isEmpty) {
      throw StateError('Empty image');
    }
    if (bytes.lengthInBytes > kMaxChatMediaBytes) {
      throw StateError('Image too large — try a smaller photo');
    }
    var contentType = _contentTypeForName(fileName ?? '');
    final mime = (mimeType ?? '').trim().toLowerCase();
    if (mime.startsWith('image/')) {
      contentType = mime;
    }
    if (!kAllowedChatMediaContentTypes.contains(contentType)) {
      contentType = 'image/jpeg';
    }

    final path = 'users/$uid/chatMedia/$safeRoom/${_uuid.v4()}.jpg';
    try {
      final ref = _storage.ref(path);
      await ref.putData(
        bytes,
        SettableMetadata(contentType: contentType),
      );
      final url = await ref.getDownloadURL();
      return ChatMediaItem(
        storagePath: path,
        contentType: contentType,
        bytes: bytes.lengthInBytes,
        downloadUrl: url,
      );
    } on FirebaseException catch (e) {
      debugPrint('chat_media_upload_failed: ${e.code}');
      throw StateError(e.message ?? e.code);
    }
  }

  static String _contentTypeForName(String name) {
    final lower = name.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }
}
