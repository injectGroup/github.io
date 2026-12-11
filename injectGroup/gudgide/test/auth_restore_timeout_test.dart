import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/services/shell_tab_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Mirrors AppShell's timeout recovery: enter shell when Auth is still verified.
class _RecoveringAuth extends FakeAccountAuth {
  var recoverCalls = 0;

  @override
  Future<void> recoverShellAfterRestoreTimeout(SessionState session) async {
    recoverCalls += 1;
    session.applyProfile(
      session.profile.copyWith(
        uid: 'recovered-uid',
        email: 'ada@example.com',
        emailVerified: true,
        fullLegalName: 'Ada Lovelace',
      ),
    );
    session.restoreCompletedOnboarding();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('Fake recover is a no-op (no hung Firebase session)', () async {
    final auth = FakeAccountAuth();
    final session = SessionState();
    await auth.recoverShellAfterRestoreTimeout(session);
    expect(session.onboardingComplete, isFalse);
  });

  test(
    'recover after hung restore enters the shell so intro is skipped',
    () async {
      final auth = _RecoveringAuth();
      final session = SessionState();

      expect(session.onboardingComplete, isFalse);
      await auth.recoverShellAfterRestoreTimeout(session);

      expect(auth.recoverCalls, 1);
      expect(session.onboardingComplete, isTrue);
      expect(session.profile.uid, 'recovered-uid');
      expect(session.profile.emailVerified, isTrue);
      // Why: timeout recovery must not unlock guide merges until Firestore
      // hydrate (or a user edit) sets guideHydrated — otherwise persist wipes.
      expect(session.guideHydrated, isFalse);
      expect(session.nationalities, isEmpty);
    },
  );

  test('ShellTabStore round-trip keeps the last tab for cold start', () async {
    await ShellTabStore.save(4);
    expect(await ShellTabStore.load(), 4);
  });
}
