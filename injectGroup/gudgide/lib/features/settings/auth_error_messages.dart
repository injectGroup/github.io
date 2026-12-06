import 'package:firebase_auth/firebase_auth.dart';

/// Which input a Firebase Auth failure belongs to, so screens can put the
/// message under the right field instead of a generic banner.
enum AuthErrorTarget { currentPassword, newEmail, newPassword, general }

class AuthErrorInfo {
  const AuthErrorInfo(this.target, this.message);

  final AuthErrorTarget target;
  final String message;
}

/// Maps Firebase Auth / local state errors to plain-language messages.
///
/// Why: raw codes like `invalid-credential` mean nothing to users, and the
/// wrong-password case must point at the password field, not the whole form.
AuthErrorInfo describeAuthError(Object error) {
  final code = error is FirebaseAuthException ? error.code : '$error';
  bool has(String fragment) => code.contains(fragment);

  if (has('wrong-password') ||
      has('invalid-credential') ||
      has('INVALID_LOGIN_CREDENTIALS')) {
    return const AuthErrorInfo(
      AuthErrorTarget.currentPassword,
      'Incorrect password. Try again.',
    );
  }
  if (has('email-already-in-use')) {
    return const AuthErrorInfo(
      AuthErrorTarget.newEmail,
      'That email is already used by another account.',
    );
  }
  if (has('invalid-email')) {
    return const AuthErrorInfo(
      AuthErrorTarget.newEmail,
      'That email does not look valid.',
    );
  }
  if (has('weak-password')) {
    return const AuthErrorInfo(
      AuthErrorTarget.newPassword,
      'Choose a stronger password — at least 8 characters with a letter and a number.',
    );
  }
  if (has('requires-recent-login')) {
    return const AuthErrorInfo(
      AuthErrorTarget.general,
      'For security, sign out, sign back in, then try again.',
    );
  }
  if (has('too-many-requests')) {
    return const AuthErrorInfo(
      AuthErrorTarget.general,
      'Too many attempts. Wait a few minutes, then try again.',
    );
  }
  if (has('network-request-failed')) {
    return const AuthErrorInfo(
      AuthErrorTarget.general,
      'No connection. Check your internet, then try again.',
    );
  }
  if (has('operation-not-allowed')) {
    return const AuthErrorInfo(
      AuthErrorTarget.general,
      'This change is not available right now. Please try again later.',
    );
  }
  if (has('email_change_cooldown')) {
    return const AuthErrorInfo(
      AuthErrorTarget.general,
      'Your email was changed recently, so it is locked for now.',
    );
  }
  if (has('not_signed_in')) {
    return const AuthErrorInfo(
      AuthErrorTarget.general,
      'Sign in again to continue.',
    );
  }
  return const AuthErrorInfo(
    AuthErrorTarget.general,
    'Something went wrong. Please try again.',
  );
}
