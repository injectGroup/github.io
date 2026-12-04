import 'package:gudgide/features/journey/journey_models.dart';

/// Per-task relocationProfile contracts for Journey companion interviews.
///
/// Why: Stage 1 defs may already set [JourneyTaskDef.collectFields]; this map
/// covers the rest of the curriculum so every submit_text / submit_file step
/// owns an explicit allowlist. Calculators, advisor checkpoints, and pure
/// education learns stay empty (no progressive-profile interview).
const kJourneyCollectFieldsByTaskId = <String, List<String>>{
  // —— Stage 1 (pathway gaps not already on the def) ——
  's1-citizen-first-move-plan': ['timelineNote', 'otherNote'],
  's1-citizen-returning-plan': ['otherNote'],
  's1-visitors-purpose': ['timelineNote', 'otherNote'],
  's1-other-diagnostic': [
    'timelineNote',
    'openToOtherDestinations',
    'otherNote',
  ],

  // —— Stage 2 ——
  's2-funding-self': ['fundingSource', 'timelineNote'],
  's2-funding-capital': ['fundingSource', 'otherNote'],
  's2-workers-english': ['englishScore', 'professionalBody'],
  's2-students-pof': ['fundingSource', 'course', 'institution'],
  's2-asylum-evidence': ['timelineNote', 'otherNote'],
  's2-family-maintenance': ['salaryAmount', 'salaryCurrency', 'otherNote'],
  's2-innovator-deck': ['fundingSource', 'otherNote'],
  's2-citizen-tax-housing': ['fundingSource', 'otherNote'],
  's2-citizen-shipping': ['timelineNote', 'otherNote'],
  's2-citizen-credit-transfer': ['otherNote'],
  's2-ancestry-funds': ['fundingSource', 'otherNote'],
  's2-religious-funds': ['fundingSource', 'otherNote'],
  's2-visitors-bank': ['fundingSource', 'otherNote'],
  's2-other-funds': ['fundingSource', 'otherNote'],

  // —— Stage 3 ——
  's3-learn-visa': ['timelineNote', 'fundingSource', 'otherNote'],
  's3-workers-cos': ['jobTitle', 'professionalBody', 'otherNote'],
  's3-students-cas': ['course', 'institution', 'fundingSource', 'otherNote'],
  's3-asylum-interview': ['timelineNote', 'otherNote'],
  's3-family-ihs': ['timelineNote', 'otherNote'],
  's3-innovator-file': ['timelineNote', 'otherNote'],
  's3-ancestry-entry': ['timelineNote', 'otherNote'],
  's3-citizen-travel-pack': ['timelineNote', 'otherNote'],
  's3-religious-entry': ['timelineNote', 'otherNote'],
  's3-visitors-border': ['timelineNote', 'otherNote'],
  's3-other-dossier': ['otherNote'],
  's3-documents-vault': ['otherNote'],
  's3-visa-decision': ['timelineNote', 'otherNote'],
  // Act / plan split (legacy s3-landing-plan / s3-citizen-landing-plan retired).
  // Pathway-scoped purpose / housing variants share the same field contracts.
  's3-students-purpose-prep': ['timelineNote', 'otherNote'],
  's3-workers-purpose-prep': ['timelineNote', 'otherNote'],
  's3-family-purpose-prep': ['timelineNote', 'otherNote'],
  's3-purpose-prep': ['timelineNote', 'otherNote'],
  's3-students-housing-search': [
    'fundingSource',
    'timelineNote',
    'otherNote',
  ],
  's3-workers-housing-search': [
    'fundingSource',
    'timelineNote',
    'otherNote',
  ],
  's3-housing-search': ['fundingSource', 'timelineNote', 'otherNote'],
  's3-housing-lease': ['otherNote'],
  's3-fx-transfer': ['fundingSource', 'otherNote'],
  's3-landing-cash': ['fundingSource', 'otherNote'],
  's3-housing-move-in': ['timelineNote', 'otherNote'],
  's3-flights-book': ['timelineNote', 'otherNote'],
  's3-travel-day': ['otherNote'],
  's3-airport-transit': ['otherNote'],
  's3-confirm-arrived': ['otherNote'],

  // —— Stage 4 ——
  's4-digital-status': ['otherNote'],
  's4-citizen-ni-id': ['otherNote'],
  's4-healthcare': ['otherNote'],
  's4-financial-rails': ['otherNote'],
  's4-citizen-electoral-roll': ['otherNote'],
  's4-housing': ['otherNote'],
  's4-family-school': ['timelineNote', 'otherNote'],

  // —— Stage 5 ——
  's5-cv': ['jobTitle', 'yearsExperience', 'targetJob'],
  's5-license': ['professionalBody', 'timelineNote'],
  's5-credit': ['otherNote'],
  's5-tax-code': ['otherNote'],
  's5-side-hustle': ['jobTitle', 'otherNote'],
  's5-citizen-self-employment': ['jobTitle', 'otherNote'],
  's5-citizen-dual-tax': ['timelineNote', 'otherNote'],

  // —— Stages 6–7 ——
  's6-family-sponsor': ['salaryAmount', 'salaryCurrency', 'otherNote'],
  's6-ilr-tracker': ['timelineNote'],
  's6-citizen-sponsor-family': [
    'salaryAmount',
    'salaryCurrency',
    'otherNote',
  ],
  's7-wealth-plan': ['fundingSource', 'otherNote'],
  's7-citizen-wealth-plan': ['fundingSource', 'otherNote'],
};

/// Resolve the companion allowlist for a task (def override wins).
List<String> resolveJourneyCollectFields(JourneyTaskDef def) {
  if (def.collectFields.isNotEmpty) {
    return List<String>.unmodifiable(def.collectFields);
  }
  final mapped = kJourneyCollectFieldsByTaskId[def.id];
  if (mapped == null || mapped.isEmpty) return const [];
  return List<String>.unmodifiable(mapped);
}
