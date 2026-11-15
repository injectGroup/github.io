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

  /// Journey pin: where the user lands on stages 1–5 (earlier = Skipped Unverified).
  static const journeyPins = <({String id, String label})>[
    (id: 'stage-1', label: 'Just starting — Stage 1 Diagnostic'),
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
