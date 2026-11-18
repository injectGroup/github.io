import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/user_profile.dart';
import 'package:gudgide/features/settings/change_email_screen.dart';
import 'package:gudgide/features/settings/change_password_screen.dart';
import 'package:gudgide/services/auth_service.dart';

/// Scripted stand-in for the account calls the two screens make.
class _ScriptedAuth implements AuthService {
  Object? failure;
  final List<String> emailChanges = [];
  final List<String> passwordChanges = [];
  final List<String> resets = [];

  @override
  Future<void> requestEmailChange({
    required SessionState session,
    required String newEmail,
    required String password,
  }) async {
    final error = failure;
    if (error != null) throw error;
    emailChanges.add(newEmail);
  }

  @override
  Future<void> changePassword({
    required SessionState session,
    required String currentPassword,
    required String newPassword,
  }) async {
    final error = failure;
    if (error != null) throw error;
    passwordChanges.add(newPassword);
  }

  @override
  Future<void> sendPasswordReset(String email) async => resets.add(email);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

SessionState _session({UserProfile? profile}) =>
    SessionState()..applyProfile(profile ?? UserProfile(email: 'ada@example.com'));

Future<void> _enter(WidgetTester tester, String key, String text) async {
  await tester.enterText(find.byKey(Key(key)), text);
  await tester.pump();
}

FilledButton _primary(WidgetTester tester) =>
    tester.widget<FilledButton>(find.byType(FilledButton));

String? _errorOf(WidgetTester tester, String key) => tester
    .widget<TextField>(find.byKey(Key(key)))
    .decoration!
    .errorText;

void main() {
  group('ChangeEmailScreen', () {
    Future<_ScriptedAuth> pumpScreen(
      WidgetTester tester, {
      UserProfile? profile,
    }) async {
      final auth = _ScriptedAuth();
      await tester.pumpWidget(
        MaterialApp(
          home: ChangeEmailScreen(session: _session(profile: profile), auth: auth),
        ),
      );
      return auth;
    }

    testWidgets('send stays gray until the email and password are valid',
        (tester) async {
      await pumpScreen(tester);
      expect(_primary(tester).onPressed, isNull);

      await _enter(tester, 'change-email-new', 'not-an-email');
      await _enter(tester, 'change-email-password', 'secret123');
      expect(_primary(tester).onPressed, isNull);

      await _enter(tester, 'change-email-new', 'ada@example.com');
      expect(
        _primary(tester).onPressed,
        isNull,
        reason: 'the same address is not a change',
      );

      await _enter(tester, 'change-email-new', 'ada.new@example.com');
      expect(_primary(tester).onPressed, isNotNull);
    });

    testWidgets('a sent link grays the button until the address changes',
        (tester) async {
      final auth = await pumpScreen(tester);
      await _enter(tester, 'change-email-new', 'ada.new@example.com');
      await _enter(tester, 'change-email-password', 'secret123');

      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      expect(auth.emailChanges, ['ada.new@example.com']);
      expect(find.text('Link sent'), findsOneWidget);
      expect(_primary(tester).onPressed, isNull);
      expect(find.text('I have verified — check now'), findsOneWidget);
    });

    testWidgets('a wrong password is reported on the password field',
        (tester) async {
      final auth = await pumpScreen(tester);
      auth.failure = FirebaseAuthException(code: 'wrong-password');
      await _enter(tester, 'change-email-new', 'ada.new@example.com');
      await _enter(tester, 'change-email-password', 'secret123');

      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      expect(
        _errorOf(tester, 'change-email-password'),
        'Incorrect password. Try again.',
      );

      // Editing the field clears the server error.
      await _enter(tester, 'change-email-password', 'secret1234');
      expect(_errorOf(tester, 'change-email-password'), isNull);
    });

    testWidgets('inside the 30 day cooldown the form is locked with a reason',
        (tester) async {
      await pumpScreen(
        tester,
        profile: UserProfile(
          email: 'ada@example.com',
          fieldMeta: {
            ProfileField.email: FieldMeta(
              confirmedAt: DateTime.now().subtract(const Duration(days: 2)),
              changeCount: 1,
            ),
          },
        ),
      );

      expect(
        tester.widget<TextField>(find.byKey(const Key('change-email-new'))).enabled,
        isFalse,
      );
      expect(_primary(tester).onPressed, isNull);
    });
  });

  group('ChangePasswordScreen', () {
    Future<_ScriptedAuth> pumpScreen(WidgetTester tester) async {
      tester.view.physicalSize = const Size(900, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final auth = _ScriptedAuth();
      await tester.pumpWidget(
        MaterialApp(
          home: ChangePasswordScreen(session: _session(), auth: auth),
        ),
      );
      return auth;
    }

    Future<void> fill(WidgetTester tester, {String confirm = 'newpass123'}) async {
      await _enter(tester, 'change-password-current', 'oldpass123');
      await _enter(tester, 'change-password-new', 'newpass123');
      await _enter(tester, 'change-password-confirm', confirm);
    }

    testWidgets('update stays gray while the confirmation does not match',
        (tester) async {
      await pumpScreen(tester);
      await fill(tester, confirm: 'newpass124');
      expect(_primary(tester).onPressed, isNull);

      await _enter(tester, 'change-password-confirm', 'newpass123');
      expect(_primary(tester).onPressed, isNotNull);
    });

    testWidgets('a password with no number is refused', (tester) async {
      await pumpScreen(tester);
      await _enter(tester, 'change-password-current', 'oldpass123');
      await _enter(tester, 'change-password-new', 'onlyletters');
      await _enter(tester, 'change-password-confirm', 'onlyletters');

      expect(_primary(tester).onPressed, isNull);
    });

    testWidgets('success grays the button until a field is edited again',
        (tester) async {
      final auth = await pumpScreen(tester);
      await fill(tester);

      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      expect(auth.passwordChanges, ['newpass123']);
      expect(find.text('Password updated'), findsOneWidget);
      expect(_primary(tester).onPressed, isNull);

      await _enter(tester, 'change-password-current', 'newpass123');
      expect(find.text('Update password'), findsOneWidget);
    });

    testWidgets('a wrong current password is shown on that field',
        (tester) async {
      final auth = await pumpScreen(tester);
      auth.failure = FirebaseAuthException(code: 'invalid-credential');
      await fill(tester);

      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      expect(
        _errorOf(tester, 'change-password-current'),
        'Incorrect password. Try again.',
      );
      expect(auth.passwordChanges, isEmpty);
    });

    testWidgets('forgot password sends a reset to the account email',
        (tester) async {
      final auth = await pumpScreen(tester);

      await tester.tap(find.text('Forgot current password?'));
      await tester.pumpAndSettle();

      expect(auth.resets, ['ada@example.com']);
    });
  });
}
