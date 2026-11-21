/// Non-web stub — WebAuthn create is unavailable.
class AdminPasskeyWeb {
  AdminPasskeyWeb._();
  static final AdminPasskeyWeb instance = AdminPasskeyWeb._();

  String? get lastCredentialId => null;
  bool get isSupported => false;

  Future<bool> register({
    required String userId,
    required String userName,
    required String displayName,
  }) async =>
      false;
}
