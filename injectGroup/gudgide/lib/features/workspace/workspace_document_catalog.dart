/// Curated high-value Documents checklist (pathway / corridor / destination filtered).
///
/// Why: one vault with section tags — never duplicate uploads per Student/Work/Travel.
library;

import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/iso_countries.dart';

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
    /// Null = all destinations. ISO alpha-2 list (e.g. `GB`, `NG`).
    this.appliesToDestinations,
    this.profileLink,
    this.journeyTaskIds = const [],
    /// Add-other purpose id (`application_evidence`, …) — vault + AI context.
    this.memberPurpose,
    /// Short free-text "what this is for" from Add other.
    this.memberPurposeNote,
  });

  final String id;
  final String title;
  final List<WorkspaceDocSection> sectionTags;
  final String hint;
  final List<MigrationPathway>? appliesToPathways;
  final List<Corridor>? appliesToCorridors;
  final List<String>? appliesToDestinations;
  final WorkspaceDocProfileLink? profileLink;
  final List<String> journeyTaskIds;
  final String? memberPurpose;
  final String? memberPurposeNote;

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

  bool matchesDestination(String? destinationCountry) {
    if (appliesToDestinations == null || appliesToDestinations!.isEmpty) {
      return true;
    }
    final effective = effectiveDestinationCountry(destinationCountry);
    return appliesToDestinations!
        .map((c) => c.trim().toUpperCase())
        .contains(effective);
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
    's3-housing-lease': 'housing_lease',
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
      hint: 'Nigeria NIN slip or national ID card used for UK applications.',
      appliesToCorridors: [Corridor.nigeria],
      appliesToDestinations: [kUkDestinationCountryCode],
      profileLink: WorkspaceDocProfileLink.nin,
    ),
    WorkspaceDocCatalogItem(
      id: 'nin_settlement',
      title: 'NIN slip (Nigeria settlement)',
      sectionTags: [WorkspaceDocSection.shared, WorkspaceDocSection.travel],
      hint: 'NIN slip or update receipt for banking, SIM, and local admin in Nigeria.',
      appliesToDestinations: [kNgDestinationCountryCode],
      profileLink: WorkspaceDocProfileLink.nin,
      journeyTaskIds: ['s4-ng-dest-nin-identity', 's4-ng-citizen-admin'],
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
      appliesToDestinations: [kUkDestinationCountryCode],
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
      appliesToDestinations: [kUkDestinationCountryCode],
    ),
    WorkspaceDocCatalogItem(
      id: 'cas',
      title: 'CAS (Confirmation of Acceptance for Studies)',
      sectionTags: [WorkspaceDocSection.student, WorkspaceDocSection.travel],
      hint: 'Official CAS from your sponsor school.',
      appliesToPathways: [MigrationPathway.students],
      appliesToDestinations: [kUkDestinationCountryCode],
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
      appliesToDestinations: [kUkDestinationCountryCode],
      journeyTaskIds: ['s3-workers-cos'],
    ),
    WorkspaceDocCatalogItem(
      id: 'atas',
      title: 'ATAS certificate',
      sectionTags: [WorkspaceDocSection.student],
      hint: 'Academic Technology Approval Scheme certificate when your course needs it.',
      appliesToPathways: [MigrationPathway.students],
      appliesToDestinations: [kUkDestinationCountryCode],
    ),
    WorkspaceDocCatalogItem(
      id: 'biometrics_confirm',
      title: 'Biometrics / IHS confirmation',
      sectionTags: [
        WorkspaceDocSection.shared,
        WorkspaceDocSection.travel,
      ],
      hint: 'Appointment confirmation or IHS payment receipt.',
      appliesToDestinations: [kUkDestinationCountryCode],
      journeyTaskIds: ['s3-family-ihs'],
    ),
    WorkspaceDocCatalogItem(
      id: 'travel_itinerary',
      title: 'Travel itinerary / tickets',
      sectionTags: [WorkspaceDocSection.travel],
      hint: 'Flights or ferry booking confirmation for arrival planning.',
      journeyTaskIds: [
        's3-citizen-travel-pack',
        's3-ng-dest-flights-book',
      ],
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
      appliesToDestinations: [kUkDestinationCountryCode],
      journeyTaskIds: [
        's3-innovator-file',
        's3-religious-entry',
        's3-visitors-border',
      ],
    ),
    WorkspaceDocCatalogItem(
      id: 'ng_entry_pack',
      title: 'Nigeria entry / permit pack',
      sectionTags: [
        WorkspaceDocSection.travel,
        WorkspaceDocSection.work,
        WorkspaceDocSection.student,
      ],
      hint: 'Entry approvals and supporting docs from official Nigerian channels.',
      appliesToDestinations: [kNgDestinationCountryCode],
      journeyTaskIds: ['s3-ng-dest-entry-prep', 's3-ng-dest-pack-docs'],
    ),
    WorkspaceDocCatalogItem(
      id: 'english_credentials',
      title: 'English test / professional registration',
      sectionTags: [WorkspaceDocSection.work],
      hint: 'Score report or registration proof for skilled work routes.',
      appliesToPathways: [MigrationPathway.workers],
      appliesToDestinations: [kUkDestinationCountryCode],
      journeyTaskIds: ['s2-workers-english'],
    ),
    WorkspaceDocCatalogItem(
      id: 'family_maintenance',
      title: 'Living-together and money proofs',
      sectionTags: [WorkspaceDocSection.shared, WorkspaceDocSection.travel],
      hint: 'Sponsor maintenance and cohabitation evidence.',
      appliesToPathways: [MigrationPathway.family],
      appliesToDestinations: [kUkDestinationCountryCode],
      journeyTaskIds: ['s2-family-maintenance'],
    ),
    WorkspaceDocCatalogItem(
      id: 'innovator_pack',
      title: 'Pitch deck / endorsement pack',
      sectionTags: [WorkspaceDocSection.work],
      hint: 'Business plan and recommendation letters.',
      appliesToPathways: [MigrationPathway.innovator],
      appliesToDestinations: [kUkDestinationCountryCode],
      journeyTaskIds: ['s2-innovator-deck'],
    ),
    WorkspaceDocCatalogItem(
      id: 'housing_lease',
      title: 'Housing lease / tenancy',
      sectionTags: [WorkspaceDocSection.shared, WorkspaceDocSection.travel],
      hint:
          'Upload the full written agreement on Journey → Get written terms '
          '(Stage 3) via Reply here paperclip or Documents; the AI reviews it '
          'in that step’s chat when you say it is ready (assistive — not legal '
          'advice). Move-in day pack is a different step.',
      // Why: suggested chip / Journey mapping is Stage 3 written-terms ACT only —
      // NG banking-housing is education, not the UK lease-review ACT.
      journeyTaskIds: ['s3-housing-lease'],
    ),
    WorkspaceDocCatalogItem(
      id: 'cv',
      title: 'Localised CV',
      sectionTags: [WorkspaceDocSection.work],
      hint: 'Localised CV for applications and professional profiles.',
      journeyTaskIds: ['s5-cv', 's5-ng-dest-cv-localise'],
    ),
  ];

  /// Checklist for the member. Corridor filters locality (NIN vs UK ID);
  /// destination hides UKVI-only rows for Nigeria relocation (and the reverse).
  static List<WorkspaceDocCatalogItem> forMember({
    MigrationPathway? pathway,
    Corridor? corridor,
    String? destinationCountry,
  }) {
    return all
        .where(
          (i) =>
              i.matchesCorridor(corridor) &&
              i.matchesDestination(destinationCountry),
        )
        .toList(growable: false);
  }

  static WorkspaceDocCatalogItem? byId(String id) {
    for (final item in all) {
      if (item.id == id) return item;
    }
    return null;
  }
}
