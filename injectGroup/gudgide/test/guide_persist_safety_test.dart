import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/iso_countries.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/services/auth_service.dart';

void main() {
  group('guideFieldsForPersist', () {
    test('omits null scalars and empty nationalities by default', () {
      final session = SessionState();
      final patch = guideFieldsForPersist(session);

      expect(patch['corridor'], session.corridor.name);
      expect(patch.containsKey('pathway'), isFalse);
      expect(patch.containsKey('nationalities'), isFalse);
      expect(patch.containsKey('travelPassportNationalities'), isFalse);
      expect(patch.containsKey('householdStatus'), isFalse);
      expect(patch.containsKey('currentResidenceCountry'), isFalse);
    });

    test('includes non-empty nationalities and pathway', () {
      final session = SessionState()
        ..updateStructuredProfile(nationalities: ['NG', 'GB'])
        ..updateGuide(pathway: MigrationPathway.students);

      final patch = guideFieldsForPersist(session);

      expect(patch['nationalities'], ['GB', 'NG']);
      expect(patch['pathway'], MigrationPathway.students.name);
    });

    test('includeEmptyGuideLists writes empty nationalities when opted in', () {
      final session = SessionState();
      final patch = guideFieldsForPersist(
        session,
        includeEmptyGuideLists: true,
      );

      expect(patch['nationalities'], isEmpty);
      expect(patch['travelPassportNationalities'], isEmpty);
    });
  });

  group('guideHydrated gate', () {
    test('restoreCompletedOnboarding does not mark guide hydrated', () {
      final session = SessionState();
      session.restoreCompletedOnboarding();

      expect(session.onboardingComplete, isTrue);
      expect(session.guideHydrated, isFalse);
      expect(session.nationalities, isEmpty);
    });

    test('updateStructuredProfile marks guide hydrated', () {
      final session = SessionState();
      expect(session.guideHydrated, isFalse);

      session.updateStructuredProfile(nationalities: ['NG']);

      expect(session.guideHydrated, isTrue);
    });

    test('resetForSignedOut clears guideHydrated', () {
      final session = SessionState()
        ..updateStructuredProfile(nationalities: ['NG']);
      expect(session.guideHydrated, isTrue);

      session.resetForSignedOut();

      expect(session.guideHydrated, isFalse);
    });
  });

  group('shouldResumeGuideIntake', () {
    test('finished account skips intake even with empty arrays', () {
      final session = SessionState()..restoreCompletedOnboarding();
      expect(session.nationalities, isEmpty);
      expect(
        SessionState.shouldResumeGuideIntake(
          onboardingComplete: session.onboardingComplete,
        ),
        isFalse,
      );
    });

    test('incomplete account may resume intake', () {
      expect(
        SessionState.shouldResumeGuideIntake(onboardingComplete: false),
        isTrue,
      );
    });

    test('login OTP pending skips intake even when complete is false', () {
      expect(
        SessionState.shouldResumeGuideIntake(
          onboardingComplete: false,
          loginOtpPending: true,
        ),
        isFalse,
      );
    });
  });

  group('login OTP challenge', () {
    test('beginLoginOtpChallenge does not clear onboardingComplete', () {
      final session = SessionState()..restoreCompletedOnboarding();
      expect(session.onboardingComplete, isTrue);

      session.beginLoginOtpChallenge();

      expect(session.loginOtpPending, isTrue);
      expect(session.onboardingComplete, isTrue);
    });

    test('restoreCompletedOnboarding can hold OTP in the same notify', () {
      final session = SessionState();
      var sawShellWithoutOtpHold = false;
      session.addListener(() {
        if (session.onboardingComplete && !session.loginOtpPending) {
          sawShellWithoutOtpHold = true;
        }
      });

      session.restoreCompletedOnboarding(holdLoginOtp: true);

      expect(session.onboardingComplete, isTrue);
      expect(session.loginOtpPending, isTrue);
      expect(sawShellWithoutOtpHold, isFalse);
    });

    test('clearLoginOtpChallenge leaves finished accounts complete', () {
      final session = SessionState()..restoreCompletedOnboarding();
      session.beginLoginOtpChallenge();

      session.clearLoginOtpChallenge(restoreShell: true);

      expect(session.loginOtpPending, isFalse);
      expect(session.onboardingComplete, isTrue);
    });
  });

  group('guideIntakeIncomplete', () {
    test('identity-complete empty guide reports incomplete', () {
      final session = SessionState()..restoreCompletedOnboarding();
      expect(session.guideIntakeIncomplete, isTrue);
    });

    test('filled guide reports complete', () {
      final session = SessionState()
        ..restoreCompletedOnboarding()
        ..updateGuide(
          pathway: MigrationPathway.students,
          readinessStage: 'Exploring universities & courses',
        )
        ..updateStructuredProfile(
          nationalities: ['NG'],
          travelPassports: ['NG'],
          currentResidenceCountry: 'NG',
          householdStatus: HouseholdStatus.solo,
        );
      expect(session.guideIntakeIncomplete, isFalse);
    });
  });

  group('accessGateFieldsForPersist', () {
    test('writes gate flags without guide keys', () {
      final session = SessionState()
        ..applyAccessGateFromProfile(
          locationGranted: true,
          legalAgeConfirmed: true,
          vpnAttestedClear: false,
        );
      final patch = accessGateFieldsForPersist(session);

      expect(patch['locationGranted'], isTrue);
      expect(patch['legalAgeConfirmed'], isTrue);
      expect(patch['vpnAttestedClear'], isFalse);
      expect(patch.containsKey('nationalities'), isFalse);
      expect(patch.containsKey('pathway'), isFalse);
      expect(patch.containsKey('identityLevel'), isFalse);
      expect(patch.containsKey('onboardingComplete'), isFalse);
    });

    test('includes onboardingComplete only when true', () {
      final incomplete = accessGateFieldsForPersist(SessionState());
      expect(incomplete.containsKey('onboardingComplete'), isFalse);

      final complete = accessGateFieldsForPersist(
        SessionState()..restoreCompletedOnboarding(),
      );
      expect(complete['onboardingComplete'], isTrue);
    });
  });
}
