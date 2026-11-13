import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

/// Uploads ID images to Firebase Storage under `users/{uid}/identity/`.
class IdentityUploadService {
  IdentityUploadService({
    FirebaseAuth? auth,
    FirebaseStorage? storage,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _storage = storage ?? FirebaseStorage.instance;

  final FirebaseAuth _auth;
  final FirebaseStorage _storage;
  final _uuid = const Uuid();

  Future<String> uploadIdentityImage({
    required Uint8List bytes,
    required String label,
    String contentType = 'image/jpeg',
  }) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      // Why: keep chat flow moving before Auth when picking a preview image.
      if (kDebugMode) {
        return 'local://preview/${label}_${_uuid.v4()}';
      }
      throw StateError('not_signed_in');
    }
    final path = 'users/$uid/identity/${label}_${_uuid.v4()}.jpg';
    final ref = _storage.ref(path);
    await ref.putData(
      bytes,
      SettableMetadata(contentType: contentType),
    );
    return ref.getDownloadURL();
  }
}
