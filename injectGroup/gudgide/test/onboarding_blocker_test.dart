import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/session_state.dart';

/// Session with every onboarding requirement met except the ones a test adds.
SessionState _sessionMeetingAllRequirements() {
  final session = SessionState()
    ..markLocationGranted()
    ..markLegalAgeConfirmed()
    ..markVpnAttestedClear();
  session.patchProfile((p) => p.copyWith(emailVerified: true));
  return session;
}

void main() {
  group('onboardingBlocker', () {
    test('reports location first when nothing is done', () {
      expect(SessionState().onboardingBlocker, OnboardingBlocker.location);
    });

    test('reports age after location', () {
      final session = SessionState()..markLocationGranted();
      expect(session.onboardingBlocker, OnboardingBlocker.legalAge);
    });

    test('reports VPN check when the device is locked, even if cleared', () {
      final session = _sessionMeetingAllRequirements()..setVpnLocked(true);
      expect(session.onboardingBlocker, OnboardingBlocker.vpnCheck);
    });

    test('reports email verification last', () {
      final session = SessionState()
        ..markLocationGranted()
        ..markLegalAgeConfirmed()
        ..markVpnAttestedClear();
      expect(session.onboardingBlocker, OnboardingBlocker.emailVerification);
    });

    test('is null exactly when completeOnboarding can finish', () {
      final session = _sessionMeetingAllRequirements();
      expect(session.onboardingBlocker, isNull);

      session.completeOnboarding(
        corridor: Corridor.nigeria,
        pathway: MigrationPathway.students,
        readinessStage: 'ready',
      );
      expect(session.onboardingComplete, isTrue);
    });

    test('is non-null when completeOnboarding would refuse', () {
      final session = SessionState();
      expect(session.onboardingBlocker, isNotNull);

      session.completeOnboarding(
        corridor: Corridor.nigeria,
        pathway: MigrationPathway.students,
        readinessStage: 'ready',
      );
      expect(session.onboardingComplete, isFalse);
    });
  });

  group('canFinishOnboardingHandoff', () {
    test('stays false when only email is verified', () {
      final session = SessionState();
      session.patchProfile((p) => p.copyWith(emailVerified: true));
      expect(session.canFinishOnboardingHandoff, isFalse);
      expect(session.onboardingBlocker, OnboardingBlocker.location);
    });

    test('is true only when gate + email are done', () {
      final session = _sessionMeetingAllRequirements();
      expect(session.canFinishOnboardingHandoff, isTrue);
    });
  });

  group('shouldEnterShellFromProfile', () {
    test('rejects Cynthia-class verified intake without onboardingComplete', () {
      expect(
        SessionState.shouldEnterShellFromProfile(
          storedOnboardingComplete: false,
        ),
        isFalse,
      );
    });

    test('allows shell only when onboardingComplete was stored', () {
      expect(
        SessionState.shouldEnterShellFromProfile(
          storedOnboardingComplete: true,
        ),
        isTrue,
      );
    });
  });

  group('restoreCompletedOnboarding', () {
    test('grandfathers access gate flags for finished accounts', () {
      final session = SessionState();
      session.restoreCompletedOnboarding(
        pathway: MigrationPathway.students,
        readinessStage: 'ready',
      );
      expect(session.onboardingComplete, isTrue);
      expect(session.accessGateComplete, isTrue);
    });
  });
}
