import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/constants.dart';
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
  });
}
