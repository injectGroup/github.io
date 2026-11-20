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
}
