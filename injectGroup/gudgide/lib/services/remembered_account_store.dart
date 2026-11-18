import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Non-secret hint about the last account that signed in on this device.
///
/// Why: sign-out clears the Firebase session and the in-memory profile, so the
/// app otherwise forgets who the user is. This hint lets onboarding recognise a
/// returning user. It never holds a password or token; Firebase Auth still
/// decides whether sign-in succeeds.
class RememberedAccount {
  const RememberedAccount({required this.email, required this.firstName});

  final String email;

  /// Empty when the account had no legal name stored yet.
  final String firstName;
}

class RememberedAccountStore {
  static const _emailKey = 'remembered_account_email';
  static const _firstNameKey = 'remembered_account_first_name';

  /// First word of a legal name, used as a friendly greeting ("Welcome back, Ada").
  static String firstNameOf(String fullLegalName) {
    final trimmed = fullLegalName.trim();
    if (trimmed.isEmpty) return '';
    return trimmed.split(RegExp(r'\s+')).first;
  }

  /// Returns the remembered account, or null when nothing is remembered.
  ///
  /// Read failures return null so a storage problem never blocks onboarding;
  /// the failure is logged so it stays visible.
  Future<RememberedAccount?> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final email = prefs.getString(_emailKey)?.trim() ?? '';
      if (email.isEmpty) return null;
      return RememberedAccount(
        email: email,
        firstName: prefs.getString(_firstNameKey)?.trim() ?? '',
      );
    } catch (e) {
      debugPrint('remembered_account_load_failed: $e');
      return null;
    }
  }

  /// Best-effort save after a successful sign-in or registration.
  ///
  /// Why: a failed write must not undo a sign-in that Firebase already accepted.
  Future<void> remember({
    required String email,
    required String firstName,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_emailKey, email.trim().toLowerCase());
      await prefs.setString(_firstNameKey, firstName.trim());
    } catch (e) {
      debugPrint('remember_account_failed: $e');
    }
  }

  /// Clears the hint. Errors are rethrown because the user explicitly asked
  /// for this device to forget the account and must see if it did not work.
  Future<void> forget() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_emailKey);
    await prefs.remove(_firstNameKey);
  }
}
