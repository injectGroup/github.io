import 'package:gudgide/core/constants.dart';
import 'package:gudgide/features/journey/journey_catalog.dart';
import 'package:gudgide/features/journey/journey_models.dart';

/// Milestone keys that survive any pathway switch (shared logistics).
const kPathwayRerouteSurvivingMilestones = <String>{
  'tb_test',
  'fx_transfer',
  'flight',
  'travel_day',
  'arrived',
  'housing_move_in',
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

/// Whether a catalog def is pathway-scoped (not shared `all`).
bool journeyTaskIsPathwayScoped(JourneyTaskDef def) =>
    def.pathwayScope != 'all';
