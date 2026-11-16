import 'package:gudgide/core/constants.dart';

/// Shared Guide choices for onboarding and Settings.
class GuideOptions {
  GuideOptions._();

  /// Pathway-specific readiness labels (situation), not Journey stage ids.
  static List<String> readinessFor(MigrationPathway? pathway) {
    switch (pathway) {
      case MigrationPathway.students:
        return const [
          'Exploring universities & courses',
          'Submitted application / awaiting offer',
          'Holding offer / awaiting CAS',
          'CAS received / preparing Student Visa',
          'Visa approved / preparing arrival',
        ];
      case MigrationPathway.workers:
        return const [
          'Searching licensed sponsor employers',
          'Interviewing / awaiting offer',
          'Offer received / waiting for CoS',
          'CoS assigned / gathering visa docs',
          'Visa approved / booking travel',
        ];
      case MigrationPathway.britishCitizen:
        return const [
          'Moving to the UK for the first time',
          'Returning after living abroad',
          'Already in the UK — settling in',
          'Sorting tax residency, housing & logistics only',
        ];
      default:
        return const [
          'Understanding eligibility & finances',
          'Preparing documents & TB test',
          'Visa submitted / awaiting decision',
          'Visa granted / pre-departure guidance',
        ];
    }
  }

  /// Why: British / dual nationals still need jobs, housing, etc. — citizenship
  /// alone is not a finished Journey. Asked after pathway for GB holders.
  static const citizenHelpPrimary = <String>[
    'Finding a job or advancing my career',
    'Buying or renting a home',
    'Banking, credit, and everyday admin',
    'Settling family — schools, healthcare, community',
    'Several of these / I’m not sure yet',
  ];

  /// Second priority after a primary help focus (includes “no second focus”).
  static const citizenHelpSecondary = <String>[
    'That’s my main focus for now',
    'Finding a job or advancing my career',
    'Buying or renting a home',
    'Banking, credit, and everyday admin',
    'Settling family — schools, healthcare, community',
  ];

  /// Journey pin: where the user lands on stages 1–5 (earlier = Skipped Unverified).
  static const journeyPins = <({String id, String label})>[
    (id: 'stage-1', label: 'Just starting — Stage 1: First steps'),
    (id: 'stage-2', label: 'Pre-departure — funding & credentials (Stage 2)'),
    (id: 'stage-3', label: 'Visa / application in progress (Stage 3)'),
    (id: 'stage-4', label: 'Just arrived — first 90 days (Stage 4)'),
    (id: 'stage-5', label: 'Fully settled — career building (Stage 5)'),
  ];

  static String labelForJourneyPin(String? stageId) {
    if (stageId == null || stageId.isEmpty) return 'Not set';
    for (final pin in journeyPins) {
      if (pin.id == stageId) return pin.label;
    }
    return stageId;
  }
}
