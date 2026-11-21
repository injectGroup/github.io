import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/auth_guidance.dart';

void main() {
  test('MFA sign-in guidance outcomes', () {
    expect(AuthGuidance.forSignInError('mfa-required').outcome, 'mfa_required');
    expect(AuthGuidance.forSignInError('mfa-cancelled').outcome, 'mfa_cancelled');
    expect(
      AuthGuidance.forSignInError('invalid-verification-code').outcome,
      'mfa_invalid_code',
    );
  });
}
