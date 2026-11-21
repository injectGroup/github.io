import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Web WebAuthn create for staff passkey preference enrollment.
class AdminPasskeyWeb {
  AdminPasskeyWeb._();
  static final AdminPasskeyWeb instance = AdminPasskeyWeb._();

  String? _lastCredentialId;
  String? get lastCredentialId => _lastCredentialId;

  bool get isSupported {
    try {
      // CredentialsContainer is always present on modern browsers; create may still fail.
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> register({
    required String userId,
    required String userName,
    required String displayName,
  }) async {
    if (!isSupported) return false;
    try {
      final challenge = _randomBytes(32);
      final userIdBytes = Uint8List.fromList(utf8.encode(userId));
      final params = <web.PublicKeyCredentialParameters>[
        web.PublicKeyCredentialParameters(type: 'public-key', alg: -7),
        web.PublicKeyCredentialParameters(type: 'public-key', alg: -257),
      ].toJS;

      final publicKey = web.PublicKeyCredentialCreationOptions(
        challenge: challenge.buffer.toJS,
        rp: web.PublicKeyCredentialRpEntity(
          name: 'gudgide',
          id: web.window.location.hostname,
        ),
        user: web.PublicKeyCredentialUserEntity(
          id: userIdBytes.buffer.toJS,
          name: userName,
          displayName: displayName,
        ),
        pubKeyCredParams: params,
        authenticatorSelection: web.AuthenticatorSelectionCriteria(
          authenticatorAttachment: 'platform',
          userVerification: 'preferred',
          residentKey: 'preferred',
        ),
        timeout: 60000,
        attestation: 'none',
      );

      final cred = await web.window.navigator.credentials
          .create(web.CredentialCreationOptions(publicKey: publicKey))
          .toDart;
      if (cred == null) return false;
      final pk = cred as web.PublicKeyCredential;
      final raw = pk.rawId.toDart;
      final bytes = raw.asUint8List();
      _lastCredentialId = base64Url.encode(bytes).replaceAll('=', '');
      return _lastCredentialId!.isNotEmpty;
    } catch (_) {
      // Why: cancel, HTTP origin, or policy — TOTP remains the Auth factor.
      return false;
    }
  }

  Uint8List _randomBytes(int length) {
    final out = Uint8List(length);
    web.window.crypto.getRandomValues(out.toJS);
    return out;
  }
}
