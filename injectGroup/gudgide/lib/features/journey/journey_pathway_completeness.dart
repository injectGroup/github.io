import 'package:gudgide/core/constants.dart';

/// How complete the Journey catalog is for a pathway through Stage 1–3.
///
/// Why: Student/Worker/Family/Citizen packs are Journey-complete; thinner packs
/// stay honest as Chat-assisted rather than pretending full ACT depth.
enum JourneyPathwayDepth {
  /// Stage 1–3 catalog can carry the member through prep → file → arrive.
  journeyComplete,

  /// Catalog covers the spine, but Chat + RAG fill route-specific gaps.
  chatAssisted,
}

/// Pathways with a real Stage 1–3 ACT spine (not stubs).
const kJourneyCompletePathways = <MigrationPathway>{
  MigrationPathway.students,
  MigrationPathway.workers,
  MigrationPathway.family,
  MigrationPathway.britishCitizen,
  MigrationPathway.nigerianCitizen,
};

/// Thin Stage 1–3 packs — honest Chat-assisted positioning.
const kChatAssistedPathways = <MigrationPathway>{
  MigrationPathway.asylum,
  MigrationPathway.visitors,
  MigrationPathway.temporaryReligious,
  MigrationPathway.innovator,
  MigrationPathway.ancestryYms,
  MigrationPathway.other,
};

JourneyPathwayDepth journeyPathwayDepth(MigrationPathway? pathway) {
  if (pathway == null) return JourneyPathwayDepth.chatAssisted;
  if (kJourneyCompletePathways.contains(pathway)) {
    return JourneyPathwayDepth.journeyComplete;
  }
  return JourneyPathwayDepth.chatAssisted;
}

bool isJourneyPathwayChatAssisted(MigrationPathway? pathway) =>
    journeyPathwayDepth(pathway) == JourneyPathwayDepth.chatAssisted;

/// Short Overview banner copy for Chat-assisted pathways.
String journeyPathwayDepthBanner(MigrationPathway? pathway) {
  final label = pathway?.label ?? 'This pathway';
  return '$label Journey steps cover the shared spine (funding, documents, '
      'travel, arrival). Route-specific gaps are Chat-assisted — ask Chat or '
      'this companion when your case does not match a catalogued step.';
}

/// Audit snapshot for curriculum docs / tests (Stage 1–3 depth).
const kJourneyPathwayDepthAudit = <String, String>{
  'students': 'journey_complete — CAS, enrolment, halls, Stage 5 career ACTs',
  'workers': 'journey_complete — CoS, job start, housing near work',
  'family': 'journey_complete — IHS, family purpose/school dates, Stage 4 school',
  'britishCitizen': 'journey_complete — repatriation / travel / NI pack',
  'nigerianCitizen':
      'journey_complete — NG returnee Stages 1–7 (destination NG depth pack)',
  'asylum': 'chat_assisted — eligibility + interview; Chat for case specifics',
  'visitors': 'chat_assisted — ties + border Q&A; Chat for itinerary edge cases',
  'temporaryReligious': 'chat_assisted — role/sponsor + entry; Chat for sponsor rules',
  'innovator': 'chat_assisted — endorsement + filing; Chat for endorsing-body detail',
  'ancestryYms': 'chat_assisted — lineage + entry; Chat for switch strategy depth',
  'other': 'chat_assisted — diagnostic + stub dossier; Chat until path clarifies',
};
