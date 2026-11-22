/// Curated high-value Documents checklist (pathway / corridor filtered).
///
/// Why: one vault with section tags — never duplicate uploads per Student/Work/Travel.
library;

import 'package:gudgide/core/constants.dart';

/// Segment filter over the single Documents vault.
enum WorkspaceDocSection {
  all,
  shared,
  student,
  work,
  travel,
}

extension WorkspaceDocSectionLabel on WorkspaceDocSection {
  String get label => switch (this) {
        WorkspaceDocSection.all => 'All',
        WorkspaceDocSection.shared => 'Shared',
        WorkspaceDocSection.student => 'Student',
        WorkspaceDocSection.work => 'Work',
        WorkspaceDocSection.travel => 'Travel',
      };

  String get tag => name;
}

/// Optional link to Profile identity uploads (not a second identity store).
enum WorkspaceDocProfileLink { passport, nin, ukId }

class WorkspaceDocCatalogItem {
  const WorkspaceDocCatalogItem({
    required this.id,
    required this.title,
    required this.sectionTags,
    required this.hint,
    this.appliesToPathways,
    this.appliesToCorridors,
    this.profileLink,
    this.journeyTaskIds = const [],
  });

  final String id;
  final String title;
  final List<WorkspaceDocSection> sectionTags;
  final String hint;
  final List<MigrationPathway>? appliesToPathways;
  final List<Corridor>? appliesToCorridors;
  final WorkspaceDocProfileLink? profileLink;
  final List<String> journeyTaskIds;

  bool matchesPathway(MigrationPathway? pathway) {
    if (appliesToPathways == null || appliesToPathways!.isEmpty) return true;
    if (pathway == null) return true;
    return appliesToPathways!.contains(pathway);
  }

  bool matchesCorridor(Corridor? corridor) {
    if (appliesToCorridors == null || appliesToCorridors!.isEmpty) return true;
    if (corridor == null) return true;
    return appliesToCorridors!.contains(corridor);
  }
}

/// Default segment for a pathway (Student / Work when applicable, else Shared).
WorkspaceDocSection defaultSegmentForPathway(MigrationPathway? pathway) {
  return switch (pathway) {
    MigrationPathway.students => WorkspaceDocSection.student,
    MigrationPathway.workers ||
    MigrationPathway.innovator ||
    MigrationPathway.temporaryReligious =>
      WorkspaceDocSection.work,
    _ => WorkspaceDocSection.shared,
  };
}

/// Segments always available — views over one vault (not separate stores).
///
/// Why: members keep Student/Work papers even when pathway shifts; filtering
/// is by tag, not by upload origin.
List<WorkspaceDocSection> visibleSegmentsForPathway(MigrationPathway? pathway) {
  return const [
    WorkspaceDocSection.all,
    WorkspaceDocSection.shared,
    WorkspaceDocSection.student,
    WorkspaceDocSection.work,
    WorkspaceDocSection.travel,
  ];
}

/// Map Journey `submit_file` task ids → checklist item ids (same vault, two doors).
String? checklistIdForJourneyTask(String taskId) {
  const map = <String, String>{
    's2-workers-english': 'english_credentials',
    's2-family-maintenance': 'family_maintenance',
    's2-innovator-deck': 'innovator_pack',
    's3-workers-cos': 'cos',
    's3-family-ihs': 'biometrics_confirm',
    's3-innovator-file': 'visa_dossier',
    's3-citizen-travel-pack': 'travel_itinerary',
    's3-religious-entry': 'visa_dossier',
    's3-visitors-border': 'visa_dossier',
    's4-housing': 'housing_lease',
    's5-cv': 'cv',
  };
  return map[taskId];
}

abstract final class WorkspaceDocumentCatalog {
  static const List<WorkspaceDocCatalogItem> all = [
    WorkspaceDocCatalogItem(
      id: 'passport',
      title: 'Passport bio page',
      sectionTags: [
        WorkspaceDocSection.shared,
        WorkspaceDocSection.student,
        WorkspaceDocSection.work,
        WorkspaceDocSection.travel,
      ],
      hint: 'Clear photo of the bio page — names and dates must match other papers.',
      profileLink: WorkspaceDocProfileLink.passport,
    ),
    WorkspaceDocCatalogItem(
      id: 'national_id',
      title: 'National ID / NIN slip',
      sectionTags: [WorkspaceDocSection.shared],
      hint: 'Nigeria NIN slip or national ID card used for applications.',
      appliesToCorridors: [Corridor.nigeria],
      profileLink: WorkspaceDocProfileLink.nin,
    ),
    WorkspaceDocCatalogItem(
      id: 'uk_id',
      title: 'UK photo ID / driving licence',
      sectionTags: [WorkspaceDocSection.shared],
      hint:
          'Driving licence or other UK photo ID from Profile — shown under Shared.',
      appliesToCorridors: [Corridor.uk],
      profileLink: WorkspaceDocProfileLink.ukId,
    ),
    WorkspaceDocCatalogItem(
      id: 'brp_visa',
      title: 'BRP / visa vignette page',
      sectionTags: [
        WorkspaceDocSection.shared,
        WorkspaceDocSection.travel,
        WorkspaceDocSection.work,
        WorkspaceDocSection.student,
      ],
      hint: 'Residence permit card or visa vignette once issued.',
    ),
    WorkspaceDocCatalogItem(
      id: 'tb_cert',
      title: 'TB test certificate',
      sectionTags: [
        WorkspaceDocSection.travel,
        WorkspaceDocSection.student,
        WorkspaceDocSection.work,
      ],
      hint: 'Clinic certificate required for many visa routes from listed countries.',
      appliesToCorridors: [Corridor.nigeria],
    ),
    WorkspaceDocCatalogItem(
      id: 'cas',
      title: 'CAS (Confirmation of Acceptance for Studies)',
      sectionTags: [WorkspaceDocSection.student, WorkspaceDocSection.travel],
      hint: 'Official CAS from your sponsor school.',
      appliesToPathways: [MigrationPathway.students],
    ),
    WorkspaceDocCatalogItem(
      id: 'cos',
      title: 'Certificate of Sponsorship (CoS)',
      sectionTags: [WorkspaceDocSection.work, WorkspaceDocSection.travel],
      hint: 'CoS details must match your job offer and visa file.',
      appliesToPathways: [
        MigrationPathway.workers,
        MigrationPathway.temporaryReligious,
      ],
      journeyTaskIds: ['s3-workers-cos'],
    ),
    WorkspaceDocCatalogItem(
      id: 'atas',
      title: 'ATAS certificate',
      sectionTags: [WorkspaceDocSection.student],
      hint: 'Academic Technology Approval Scheme certificate when your course needs it.',
      appliesToPathways: [MigrationPathway.students],
    ),
    WorkspaceDocCatalogItem(
      id: 'biometrics_confirm',
      title: 'Biometrics / IHS confirmation',
      sectionTags: [
        WorkspaceDocSection.shared,
        WorkspaceDocSection.travel,
      ],
      hint: 'Appointment confirmation or IHS payment receipt.',
      journeyTaskIds: ['s3-family-ihs'],
    ),
    WorkspaceDocCatalogItem(
      id: 'travel_itinerary',
      title: 'Travel itinerary / tickets',
      sectionTags: [WorkspaceDocSection.travel],
      hint: 'Flights or ferry booking confirmation for arrival planning.',
      journeyTaskIds: ['s3-citizen-travel-pack'],
    ),
    WorkspaceDocCatalogItem(
      id: 'visa_dossier',
      title: 'Visa / entry clearance pack',
      sectionTags: [
        WorkspaceDocSection.travel,
        WorkspaceDocSection.work,
        WorkspaceDocSection.student,
      ],
      hint: 'Combined application pack or clearance documents.',
      journeyTaskIds: [
        's3-innovator-file',
        's3-religious-entry',
        's3-visitors-border',
      ],
    ),
    WorkspaceDocCatalogItem(
      id: 'english_credentials',
      title: 'English test / professional registration',
      sectionTags: [WorkspaceDocSection.work],
      hint: 'Score report or registration proof for skilled work routes.',
      appliesToPathways: [MigrationPathway.workers],
      journeyTaskIds: ['s2-workers-english'],
    ),
    WorkspaceDocCatalogItem(
      id: 'family_maintenance',
      title: 'Living-together and money proofs',
      sectionTags: [WorkspaceDocSection.shared, WorkspaceDocSection.travel],
      hint: 'Sponsor maintenance and cohabitation evidence.',
      appliesToPathways: [MigrationPathway.family],
      journeyTaskIds: ['s2-family-maintenance'],
    ),
    WorkspaceDocCatalogItem(
      id: 'innovator_pack',
      title: 'Pitch deck / endorsement pack',
      sectionTags: [WorkspaceDocSection.work],
      hint: 'Business plan and recommendation letters.',
      appliesToPathways: [MigrationPathway.innovator],
      journeyTaskIds: ['s2-innovator-deck'],
    ),
    WorkspaceDocCatalogItem(
      id: 'housing_lease',
      title: 'Housing lease / tenancy',
      sectionTags: [WorkspaceDocSection.shared, WorkspaceDocSection.travel],
      hint: 'Draft or signed lease for scam-free review.',
      journeyTaskIds: ['s4-housing'],
    ),
    WorkspaceDocCatalogItem(
      id: 'cv',
      title: 'Localised CV',
      sectionTags: [WorkspaceDocSection.work],
      hint: 'UK-style CV for applications and LinkedIn.',
      journeyTaskIds: ['s5-cv'],
    ),
  ];

  /// Checklist for the member. Corridor still filters locality (NIN vs UK ID);
  /// pathway no longer hides Student/Work tags — those stay reachable as vault views.
  static List<WorkspaceDocCatalogItem> forMember({
    MigrationPathway? pathway,
    Corridor? corridor,
  }) {
    return all
        .where((i) => i.matchesCorridor(corridor))
        .toList(growable: false);
  }

  static WorkspaceDocCatalogItem? byId(String id) {
    for (final item in all) {
      if (item.id == id) return item;
    }
    return null;
  }
}
