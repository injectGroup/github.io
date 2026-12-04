import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/iso_countries.dart';
import 'package:gudgide/features/journey/journey_catalog.dart';
import 'package:gudgide/features/journey/journey_models.dart';

/// Milestone keys that survive any pathway switch (shared logistics).
const kPathwayRerouteSurvivingMilestones = <String>{
  'tb_test',
  'visa_decision',
  'fx_transfer',
  'flight',
  'travel_day',
  'arrived',
  'housing_move_in',
};

/// Logistics milestones that are destination-flavoured — drop on GB↔NG flips
/// so Journey companion does not bridge UKVI TB/visa into a Nigeria curriculum.
const kDestinationFlipDropMilestones = <String>{
  'tb_test',
  'vac_biometrics',
  'visa_interview',
  'visa_decision',
  'fx_transfer',
  'flight',
  'flights',
  'travel_day',
  'airport_transit',
  'arrived',
  'housing_move_in',
  'purpose_start',
  'housing_search',
  'ng_landing_cash',
  'ng_temp_housing',
  'ng_first_90',
  'ng_banking_housing',
  'ng_sim_power',
  'ng_nin',
  'ng_healthcare',
  'ng_scam_housing_job',
  'ng_campus_settle',
  'ng_citizen_admin',
  'ng_cv_localised',
  'ng_career_brief',
};

/// Milestone keys that are purpose/housing flavoured — remapped or dropped.
const kPathwayReroutePathwayMilestones = <String>{
  'purpose_start',
  'housing_search',
};

/// Plan for a catalog-aware pathway switch.
class PathwayReroutePlan {
  const PathwayReroutePlan({
    required this.from,
    required this.to,
    required this.carryTaskIds,
    required this.retireTaskIds,
    required this.freshTaskIds,
    required this.survivingMilestoneKeys,
    required this.dropMilestoneKeys,
  });

  final MigrationPathway? from;
  final MigrationPathway to;
  final Set<String> carryTaskIds;
  final Set<String> retireTaskIds;
  final Set<String> freshTaskIds;
  final Set<String> survivingMilestoneKeys;
  final Set<String> dropMilestoneKeys;

  /// Human-readable summary for Settings / Journey after switch.
  String get memberSummary {
    final carried = carryTaskIds.length;
    final retired = retireTaskIds.length;
    final added = freshTaskIds.difference(carryTaskIds).length;
    return 'Pathway updated to ${to.label}. Kept $carried matching steps, '
        'retired $retired old pathway steps, added $added new steps. '
        'Shared travel milestones were kept where still valid.';
  }
}

/// Build the carry / retire / milestone plan for a pathway change.
///
/// Why: profile-only pathway swaps used to orphan Stage 3 state; this contract
/// keeps shared verified work and drops pathway-scoped tasks that no longer
/// match the new catalog.
PathwayReroutePlan planPathwayReroute({
  required MigrationPathway? from,
  required MigrationPathway to,
  required Iterable<String> priorTaskIds,
  Corridor? corridor,
  String? destinationCountry,
  Map<String, String> selectedTracks = const {},
  Set<String> priorMilestoneKeys = const {},
}) {
  final fresh = JourneyCatalog.tasksFor(
    pathway: to,
    corridor: corridor,
    destinationCountry: destinationCountry,
    selectedTracks: selectedTracks,
  );
  final freshIds = fresh.map((t) => t.id).toSet();
  final prior = priorTaskIds.toSet();
  final carry = prior.intersection(freshIds);
  final retire = prior.difference(freshIds);

  final surviving = <String>{};
  final drop = <String>{};
  for (final key in priorMilestoneKeys) {
    if (kPathwayRerouteSurvivingMilestones.contains(key)) {
      surviving.add(key);
    } else if (kPathwayReroutePathwayMilestones.contains(key)) {
      // Why: Student enrolment dates ≠ Worker job start — re-prove on new path.
      drop.add(key);
    } else {
      surviving.add(key);
    }
  }

  return PathwayReroutePlan(
    from: from,
    to: to,
    carryTaskIds: carry,
    retireTaskIds: retire,
    freshTaskIds: freshIds,
    survivingMilestoneKeys: surviving,
    dropMilestoneKeys: drop,
  );
}

/// True when the effective destination ISO changed (null/empty treated as GB).
bool destinationCountryChanged(String? from, String? to) =>
    effectiveDestinationCountry(from) != effectiveDestinationCountry(to);

/// Human summary after a destination curriculum switch.
String destinationRerouteMemberSummary({
  required String? fromDestination,
  required String? toDestination,
  required PathwayReroutePlan plan,
}) {
  final fromLabel = IsoCountries.labelFor(
    effectiveDestinationCountry(fromDestination),
  );
  final toLabel = IsoCountries.labelFor(
    effectiveDestinationCountry(toDestination),
  );
  final carried = plan.carryTaskIds.length;
  final retired = plan.retireTaskIds.length;
  final added = plan.freshTaskIds.difference(plan.carryTaskIds).length;
  return 'Destination updated from $fromLabel to $toLabel. Kept $carried '
      'matching steps, retired $retired old destination steps, added $added '
      'new steps. Travel milestones were reset for the new destination.';
}

/// Whether a catalog def is pathway-scoped (not shared `all`).
bool journeyTaskIsPathwayScoped(JourneyTaskDef def) =>
    def.pathwayScope != 'all';
