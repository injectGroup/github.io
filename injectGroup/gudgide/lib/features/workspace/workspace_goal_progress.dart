/// Pure Path A goal progress + check-in cadence helpers (no UI / Firestore).
///
/// Why: list cards and detail sheets must share one definition of “saved vs
/// target” and “next / overdue check-in” without inventing eligibility numbers.
library;

import 'package:gudgide/features/workspace/workspace_goal_models.dart';

const kGoalCheckinTitlePrefix = 'Goal check-in · ';

/// Cadence → days until the next member check-in reminder.
int goalCheckinCadenceDays(String cadence) {
  return switch (cadence.toLowerCase().trim()) {
    'weekly' => 7,
    'fortnightly' => 14,
    _ => 30,
  };
}

DateTime nextGoalCheckinDue({
  required DateTime from,
  required String cadence,
}) {
  return from.toUtc().add(Duration(days: goalCheckinCadenceDays(cadence)));
}

/// Sum of check-in [WorkspaceCheckin.actualValue] (nulls ignored).
double? sumGoalCheckinActuals(Iterable<WorkspaceCheckin> checkins) {
  var any = false;
  var total = 0.0;
  for (final c in checkins) {
    final v = c.actualValue;
    if (v == null) continue;
    any = true;
    total += v;
  }
  return any ? total : null;
}

class GoalProgressSummary {
  const GoalProgressSummary({
    required this.savedTotal,
    required this.targetAmount,
    required this.progressFraction,
    required this.lastCheckinAt,
    required this.lastOnTrack,
    required this.nextCheckinDue,
    required this.overdue,
  });

  final double? savedTotal;
  final double? targetAmount;

  /// 0–1 when [targetAmount] > 0 and [savedTotal] is known; else null.
  final double? progressFraction;

  final DateTime? lastCheckinAt;
  final bool? lastOnTrack;
  final DateTime? nextCheckinDue;
  final bool overdue;

  bool get hasProgress =>
      progressFraction != null ||
      (savedTotal != null && targetAmount != null);
}

/// Aggregate check-ins + cadence into card/detail progress.
GoalProgressSummary summarizeGoalProgress({
  required double? targetAmount,
  required String reviewCadence,
  required List<WorkspaceCheckin> checkins,
  DateTime? anchorAt,
  DateTime? now,
  bool goalActive = true,
}) {
  final clock = (now ?? DateTime.now()).toUtc();
  final sorted = [...checkins]..sort((a, b) => b.at.compareTo(a.at));
  final last = sorted.isEmpty ? null : sorted.first;
  final saved = sumGoalCheckinActuals(sorted);
  double? fraction;
  final target = targetAmount;
  if (target != null && target > 0 && saved != null) {
    fraction = (saved / target).clamp(0.0, 1.0);
  }

  final base = last?.at ?? anchorAt;
  final next = base == null
      ? null
      : nextGoalCheckinDue(from: base, cadence: reviewCadence);
  final overdue = goalActive &&
      next != null &&
      next.isBefore(clock) &&
      (last == null || last.at.isBefore(next));

  return GoalProgressSummary(
    savedTotal: saved,
    targetAmount: target,
    progressFraction: fraction,
    lastCheckinAt: last?.at,
    lastOnTrack: last?.onTrack,
    nextCheckinDue: next,
    overdue: overdue,
  );
}

/// Parse `Goal check-in · {title}` → title, or null if not a goal check-in title.
String? goalTitleFromCheckinEventTitle(String title) {
  final t = title.trim();
  if (!t.startsWith(kGoalCheckinTitlePrefix)) return null;
  final rest = t.substring(kGoalCheckinTitlePrefix.length).trim();
  return rest.isEmpty ? null : rest;
}

bool isGoalCheckinCalendarTitle(String title) =>
    goalTitleFromCheckinEventTitle(title) != null;
