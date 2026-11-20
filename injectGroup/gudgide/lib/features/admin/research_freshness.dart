/// How current a dated research brief or verified source is.
enum ResearchFreshness {
  notResearched('Not researched yet'),
  fresh('Up to date'),
  dueSoon('Due soon'),
  overdue('Overdue');

  const ResearchFreshness(this.label);

  final String label;
}

/// Freshness against the next review date.
///
/// Why a missing [nextDue] counts as overdue: a researched item with no review
/// date has no schedule, so staff should look at it rather than trust it.
ResearchFreshness researchFreshness({
  required bool researched,
  required DateTime? nextDue,
  required DateTime now,
  Duration dueSoonWindow = const Duration(days: 2),
}) {
  if (!researched) {
    return ResearchFreshness.notResearched;
  }
  if (nextDue == null || !nextDue.isAfter(now)) {
    return ResearchFreshness.overdue;
  }
  if (nextDue.difference(now) <= dueSoonWindow) {
    return ResearchFreshness.dueSoon;
  }
  return ResearchFreshness.fresh;
}
