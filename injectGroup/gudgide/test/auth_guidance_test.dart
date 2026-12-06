import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/auth_guidance.dart';

void main() {
  group('forSignInError', () {
    test('every credential-mismatch code gets the same neutral answer', () {
      final answers = AuthGuidance.credentialMismatchCodes
          .map(AuthGuidance.forSignInError)
          .toSet();

      expect(answers, {AuthGuidance.credentialsRejected});
      expect(AuthGuidance.credentialsRejected.outcome, 'credentials_rejected');
    });

    test('an unknown email is indistinguishable from a wrong password', () {
      expect(
        AuthGuidance.forSignInError('user-not-found').message,
        AuthGuidance.forSignInError('wrong-password').message,
      );
    });

    test('maps the operational failures to their own outcomes', () {
      expect(
        AuthGuidance.forSignInError('too-many-requests').outcome,
        'too_many_requests',
      );
      expect(
        AuthGuidance.forSignInError('network-request-failed').outcome,
        'network_error',
      );
      expect(
        AuthGuidance.forSignInError('user-disabled').outcome,
        'account_disabled',
      );
      expect(
        AuthGuidance.forSignInError('invalid-email').outcome,
        'invalid_email',
      );
    });

    test('transient failures ask for a reply and open help chat', () {
      final network =
          AuthGuidance.forSignInError('network-request-failed');
      expect(network.opensHelpChat, isTrue);
      expect(network.message, contains(AuthGuidance.replyToRetryHint));

      final generic = AuthGuidance.forSignInError('some-new-firebase-code');
      expect(generic.opensHelpChat, isTrue);
      expect(generic.message, contains(AuthGuidance.replyToRetryHint));

      expect(AuthGuidance.credentialsRejected.opensHelpChat, isFalse);
      expect(AuthGuidance.passwordTooShort.opensHelpChat, isFalse);
    });

    test('a disabled account points at support', () {
      expect(
        AuthGuidance.forSignInError('user-disabled').message,
        contains('support@gudgide.com'),
      );
    });

    test('an unrecognised code falls back to a generic outcome', () {
      expect(
        AuthGuidance.forSignInError('some-new-firebase-code').outcome,
        'sign_in_failed',
      );
    });

    test('no user-facing text leaks a raw error code', () {
      const codes = [
        'wrong-password',
        'invalid-credential',
        'user-not-found',
        'too-many-requests',
        'network-request-failed',
        'user-disabled',
        'invalid-email',
        'some-new-firebase-code',
      ];
      for (final code in codes) {
        final text = AuthGuidance.forSignInError(code).message;
        expect(text, isNot(contains(code)), reason: code);
      }
    });
  });

  group('forPasswordResetError', () {
    test('maps each reset failure to its own outcome', () {
      expect(
        AuthGuidance.forPasswordResetError('invalid-email').outcome,
        'invalid_email',
      );
      expect(
        AuthGuidance.forPasswordResetError('too-many-requests').outcome,
        'reset_rate_limited',
      );
      expect(
        AuthGuidance.forPasswordResetError('network-request-failed').outcome,
        'network_error',
      );
      expect(
        AuthGuidance.forPasswordResetError('anything-else').outcome,
        'reset_failed',
      );
    });
  });

  group('passwordResetRequested', () {
    test('never confirms or denies that an account exists', () {
      final text = AuthGuidance.passwordResetRequested.message.toLowerCase();

      expect(text, contains('if an account exists'));
      expect(text, isNot(contains('we found')));
      expect(text, isNot(contains('no account')));
    });

    test('mid-signup nothing-saved copy is honest and blocks fake reset claims',
        () {
      expect(
        AuthGuidance.signupNothingSaved.message.toLowerCase(),
        contains('nothing was saved'),
      );
      expect(
        AuthGuidance.signupNothingSaved.instruction.toLowerCase(),
        contains('do not say a reset email was sent'),
      );
      expect(
        AuthGuidance.registerNothingSaved.message.toLowerCase(),
        contains('nothing was saved'),
      );
    });

    test('tells the guide not to reveal account existence', () {
      expect(
        AuthGuidance.passwordResetRequested.instruction,
        contains('Never say whether an account exists'),
      );
      expect(
        AuthGuidance.credentialsRejected.instruction,
        contains('Never say whether an account exists'),
      );
    });
  });

  group('toAuthEvent', () {
    test('carries outcome, email and an operational code, never a password', () {
      final event = AuthGuidance.forSignInError('too-many-requests')
          .toAuthEvent(email: 'ada@example.com', code: 'too-many-requests');

      expect(event, {
        'outcome': 'too_many_requests',
        'code': 'too-many-requests',
        'email': 'ada@example.com',
      });
      expect(
        event.keys.map((k) => k.toLowerCase()),
        isNot(contains('password')),
      );
    });

    test('drops credential-mismatch codes so the guide cannot infer existence', () {
      for (final code in AuthGuidance.credentialMismatchCodes) {
        final event = AuthGuidance.forSignInError(code)
            .toAuthEvent(email: 'ada@example.com', code: code);

        expect(event.containsKey('code'), isFalse, reason: code);
        expect(event.values, isNot(contains('user-not-found')), reason: code);
      }
    });

    test('omits an empty code', () {
      final event = AuthGuidance.passwordResetRequested
          .toAuthEvent(email: 'ada@example.com');

      expect(event.containsKey('code'), isFalse);
    });
  });
}
