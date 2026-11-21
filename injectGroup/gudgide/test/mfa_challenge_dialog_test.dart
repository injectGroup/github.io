import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/services/admin_mfa_service.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/widgets/mfa_challenge_dialog.dart';

class _FakeResolver implements MultiFactorResolver {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('MFA dialog shows the account email under challenge', (
    tester,
  ) async {
    final session = SessionState();
    final challenge = AdminMfaChallengeException(
      resolver: _FakeResolver(),
      email: 'team@gudgide.com',
      password: 'unused-in-dialog-body',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return Scaffold(
              body: FilledButton(
                onPressed: () {
                  showMfaChallengeDialog(
                    context: context,
                    session: session,
                    challenge: challenge,
                    auth: FakeAccountAuth(),
                    contextMessage:
                        'This email already has a gudgide account with two-factor sign-in.',
                  );
                },
                child: const Text('Open MFA'),
              ),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('Open MFA'));
    await tester.pumpAndSettle();

    expect(find.text('team@gudgide.com'), findsOneWidget);
    expect(find.text('Account'), findsOneWidget);
    expect(
      find.textContaining('already has a gudgide account with two-factor'),
      findsOneWidget,
    );
    expect(find.text('Verify it’s you'), findsOneWidget);
  });
}
