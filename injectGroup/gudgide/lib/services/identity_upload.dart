import 'dart:convert';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

/// Uploads ID / profile images under `users/{uid}/identity/`.
///
/// Why: Flutter web → Storage hits bucket CORS. On web we use a callable that
/// writes with Admin SDK; native keeps a direct [putData] path.
class IdentityUploadService {
  IdentityUploadService({
    FirebaseAuth? auth,
    FirebaseStorage? storage,
    FirebaseFunctions? functions,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _storage = storage ?? FirebaseStorage.instance,
        _functions = functions ?? FirebaseFunctions.instance;

  final FirebaseAuth _auth;
  final FirebaseStorage _storage;
  final FirebaseFunctions _functions;
  final _uuid = const Uuid();

  Future<String> uploadIdentityImage({
    required Uint8List bytes,
    required String label,
    String contentType = 'image/jpeg',
  }) async {
    if (bytes.isEmpty) {
      throw StateError('empty_image');
    }
    // Why: callable JSON payload grows with base64 — reject oversized photos early.
    const maxBytes = 3 * 1024 * 1024;
    if (bytes.lengthInBytes > maxBytes) {
      throw StateError('image_too_large');
    }

    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      // Why: never return local:// — Profile would look uploaded until hot
      // restart, then vanish (bytes gone; NetworkImage rejects local URLs).
      throw StateError('not_signed_in');
    }

    if (kIsWeb) {
      return _uploadViaCallable(
        bytes: bytes,
        label: label,
        contentType: contentType,
      );
    }

    try {
      final path = 'users/$uid/identity/${label}_${_uuid.v4()}.jpg';
      final ref = _storage.ref(path);
      await ref.putData(
        bytes,
        SettableMetadata(contentType: contentType),
      );
      return await ref.getDownloadURL();
    } on FirebaseException catch (e) {
      // Why: some native environments still hit CORS-like failures — fall back.
      debugPrint('identity_upload_direct_failed: ${e.code} ${e.message}');
      return _uploadViaCallable(
        bytes: bytes,
        label: label,
        contentType: contentType,
      );
    }
  }

  Future<String> _uploadViaCallable({
    required Uint8List bytes,
    required String label,
    required String contentType,
  }) async {
    try {
      final callable = _functions.httpsCallable(
        'uploadIdentityImage',
        options: HttpsCallableOptions(timeout: const Duration(seconds: 60)),
      );
      final result = await callable.call(<String, dynamic>{
        'label': label,
        'contentType': contentType,
        'bytesBase64': base64Encode(bytes),
      });
      final data = Map<String, dynamic>.from(result.data as Map);
      final url = '${data['downloadUrl'] ?? ''}'.trim();
      if (!url.startsWith('https://') && !url.startsWith('http://')) {
        throw StateError('upload_missing_url');
      }
      return url;
    } on FirebaseFunctionsException catch (e) {
      debugPrint('uploadIdentityImage failed: ${e.code} ${e.message}');
      throw StateError(e.message ?? e.code);
    }
  }
}
