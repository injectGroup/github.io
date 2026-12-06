/// Plain-language outcomes for sign-in and password-reset results.
///
/// Why: Firebase codes are for logs, not people. One pure mapping keeps the
/// wording consistent, keeps raw codes out of chat, and gives the guide a
/// structured event to narrate instead of letting it improvise an explanation
/// that could reveal whether an account exists for an email.
library;

class AuthGuidance {
  const AuthGuidance({
    required this.outcome,
    required this.message,
    required this.instruction,
    this.opensHelpChat = false,
  });

  /// Stable id sent to the guide as `authEvent.outcome`.
  final String outcome;

  /// Text shown when the guide is unreachable or returns nothing usable.
  /// Also the wording baseline the guide is told to stay consistent with.
  final String message;

  /// What the guide must do with this event (never contains user secrets).
  final String instruction;

  /// Why: transient / help-needed outcomes leave the password box useless for
  /// a chat reply ("try again", "help", "send a reset"). The composer should
  /// switch to chat mode. Keep false for wrong/short password so they can
  /// retype the secret immediately.
  final bool opensHelpChat;

  /// Shared recovery line for unreachable / transient failures.
  /// Why: matches guide-offline recovery — reply is the retry path.
  static const replyToRetryHint =
      'Reply here when you’re ready and I’ll help you try again.';

  /// `authEvent` for `ragChat`. Never includes a password.
  ///
  /// Why: the raw code is dropped for credential mismatches — `user-not-found`
  /// would let the guide infer that no account exists for the email.
  Map<String, String> toAuthEvent({required String email, String? code}) {
    final sendCode =
        code != null && code.isNotEmpty && !credentialMismatchCodes.contains(code);
    return {
      'outcome': outcome,
      if (sendCode) 'code': code,
      'email': email,
    };
  }

  /// Codes Firebase uses for "this email + password pair is not valid".
  /// Why: with email-enumeration protection on, an unknown email and a wrong
  /// password are indistinguishable, so both get the same neutral answer.
  static const credentialMismatchCodes = {
    'wrong-password',
    'invalid-credential',
    'invalid-login-credentials',
    'user-not-found',
  };

  static const _neverRevealAccount =
      'Never say whether an account exists for this email.';

  static const _invalidEmail = AuthGuidance(
    outcome: 'invalid_email',
    message: 'That email doesn’t look valid. Check it and try again.',
    instruction:
        'The email address is malformed. Ask them to check it and type it again.',
  );

  static const _networkError = AuthGuidance(
    outcome: 'network_error',
    opensHelpChat: true,
    message:
        'I couldn’t reach the sign-in service. Check your connection. '
        '$replyToRetryHint',
    instruction:
        'The device could not reach the sign-in service. Ask them to check '
        'their connection and reply here when ready so you can help them try '
        'again. The password box is already in chat mode.',
  );

  static const credentialsRejected = AuthGuidance(
    outcome: 'credentials_rejected',
    message:
        'That email and password don’t match. Check the email shown above the '
        'password box (a saved staff login on this device can fill the wrong '
        'password), try again, or tap “Forgot password?”.',
    instruction:
        'Sign-in was rejected: the email and password do not match. Remind them '
        'to confirm the email shown above the password box — a password manager '
        'may have filled another account’s password. $_neverRevealAccount '
        'Offer to retry the password or to email a reset link.',
  );

  static const passwordTooShort = AuthGuidance(
    outcome: 'password_too_short',
    message:
        'gudgide passwords are at least 8 characters, so that can’t be right. Try again, or tap “Forgot password?”.',
    instruction:
        'The password they entered is shorter than 8 characters, so it was not sent to sign-in. '
        'Ask them to re-enter it or offer a reset link. Never ask them to tell you the password.',
  );

  static const passwordResetRequested = AuthGuidance(
    outcome: 'reset_requested',
    message:
        'If an account exists for that email, a reset link is on its way. Check your inbox and spam folder, then come back and sign in with your new password.',
    instruction:
        'A password reset email was requested. Say that if an account exists for that email a link has been sent, '
        'to check inbox and spam, then return here and sign in with the new password. $_neverRevealAccount',
  );

  /// Mid create-password: Auth never received the email, so a reset cannot
  /// arrive. Honest here is safe — we are not on the public sign-in path.
  static const signupNothingSaved = AuthGuidance(
    outcome: 'signup_nothing_saved',
    message:
        'No gudgide account was created for that email yet — nothing was saved. '
        'Type a password below to create the account. Password recovery only '
        'works after signup succeeds.',
    instruction:
        'Signup never created a Firebase Auth user for this email. Tell them '
        'nothing was saved and to type a password to finish creating the '
        'account. Do not say a reset email was sent. Never ask for the password '
        'in chat.',
  );

  /// Auth create failed before any Firebase write stuck.
  static const registerNothingSaved = AuthGuidance(
    outcome: 'register_nothing_saved',
    message:
        'I could not create the account — nothing was saved in Firebase. '
        'Type a password again to try creating it.',
    instruction:
        'Account creation failed before Auth saved the user. Say nothing was '
        'saved and ask them to type a password again. Never ask them to send '
        'you a password. Do not offer a reset link as if the account exists.',
  );

  static const mfaRequired = AuthGuidance(
    outcome: 'mfa_required',
    message:
        'That account has two-factor sign-in. Enter the 6-digit authenticator '
        'code for the email shown in the dialog (Cancel if that is not the '
        'account you meant).',
    instruction:
        'Sign-in needs a second factor for the email shown in the MFA dialog. '
        'If they meant a different customer email, tell them to Cancel and use '
        '“Not you? Start fresh” or “Use a different email”. Never ask them to '
        'paste the code into chat — the app has a dedicated field.',
  );

  static const mfaCancelled = AuthGuidance(
    outcome: 'mfa_cancelled',
    opensHelpChat: true,
    message:
        'Sign-in was cancelled before the second factor. $replyToRetryHint',
    instruction:
        'They cancelled the MFA step. Ask them to reply when ready to retry '
        'sign-in. Never ask for the code in chat.',
  );

  static AuthGuidance forSignInError(String code) {
    if (credentialMismatchCodes.contains(code)) return credentialsRejected;
    switch (code) {
      case 'second-factor-required':
      case 'mfa-required':
        return mfaRequired;
      case 'mfa-cancelled':
        return mfaCancelled;
      case 'invalid-verification-code':
        return const AuthGuidance(
          outcome: 'mfa_invalid_code',
          message:
              'That authenticator code didn’t work. Wait for a fresh 6-digit code and try again.',
          instruction:
              'The MFA code was wrong or expired. Ask them to try the latest code in the app field — never in chat.',
        );
      case 'too-many-requests':
        return const AuthGuidance(
          outcome: 'too_many_requests',
          opensHelpChat: true,
          message:
              'There have been too many sign-in attempts. Wait a few minutes, '
              'or tap “Forgot password?” to reset it with an emailed link. '
              '$replyToRetryHint',
          instruction:
              'Sign-in is temporarily blocked after too many attempts. Tell '
              'them to wait a few minutes or reset the password by email, and '
              'invite a reply when they are ready.',
        );
      case 'network-request-failed':
        return _networkError;
      case 'user-disabled':
        return const AuthGuidance(
          outcome: 'account_disabled',
          opensHelpChat: true,
          message:
              'This account has been disabled. Email support@gudgide.com and '
              'the team will help. $replyToRetryHint',
          instruction:
              'The account is disabled. Point them to support@gudgide.com. Do not speculate about why. Invite a reply if they need help wording the email.',
        );
      case 'invalid-email':
        return _invalidEmail;
      default:
        return const AuthGuidance(
          outcome: 'sign_in_failed',
          opensHelpChat: true,
          message:
              'I couldn’t sign you in just now. $replyToRetryHint',
          instruction:
              'Sign-in failed for an unknown reason. Apologise briefly and ask '
              'them to reply here so you can help them try again. Do not quote '
              'error codes.',
        );
    }
  }

  static AuthGuidance forPasswordResetError(String code) {
    switch (code) {
      case 'invalid-email':
        return _invalidEmail;
      case 'too-many-requests':
        return const AuthGuidance(
          outcome: 'reset_rate_limited',
          opensHelpChat: true,
          message:
              'A reset link was requested very recently. Wait a few minutes '
              'before asking again, and check your spam folder. $replyToRetryHint',
          instruction:
              'Reset emails are rate limited. Tell them to wait a few minutes, '
              'check spam, and reply here when ready.',
        );
      case 'network-request-failed':
        return _networkError;
      default:
        return const AuthGuidance(
          outcome: 'reset_failed',
          opensHelpChat: true,
          message:
              'I couldn’t send the reset link right now. $replyToRetryHint',
          instruction:
              'The reset email could not be sent. Apologise briefly and ask '
              'them to reply here so you can help them try again. Do not quote '
              'error codes.',
        );
    }
  }
}
