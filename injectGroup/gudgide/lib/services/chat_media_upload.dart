import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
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

  /// Opens the gallery (or [source]), compresses toward &lt;150KB, uploads.
  ///
  /// Returns null when the member cancels. Throws [StateError] on auth/upload
  /// failure with a short message for SnackBars.
  Future<ChatMediaItem?> pickAndUpload({
    required String roomId,
    ImageSource source = ImageSource.gallery,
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
    if (payload.isEmpty) {
      throw StateError('Empty image');
    }
    if (payload.lengthInBytes > kMaxChatMediaBytes) {
      throw StateError('Image too large — try a smaller photo');
    }
    var contentType = _contentTypeForName(picked.name);
    if (!kAllowedChatMediaContentTypes.contains(contentType)) {
      contentType = 'image/jpeg';
    }

    final path = 'users/$uid/chatMedia/$safeRoom/${_uuid.v4()}.jpg';
    try {
      final ref = _storage.ref(path);
      await ref.putData(
        payload,
        SettableMetadata(contentType: contentType),
      );
      final url = await ref.getDownloadURL();
      return ChatMediaItem(
        storagePath: path,
        contentType: contentType,
        bytes: payload.lengthInBytes,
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
