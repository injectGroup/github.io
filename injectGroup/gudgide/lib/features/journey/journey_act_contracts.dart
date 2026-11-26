/// Phase 1 Stage 3 act-loop contracts (no new [JourneyTaskKind]).
///
/// Why: completion must require booking proof (milestone booked/done), not
/// cite-and-close. Keep in sync with `functions/lib/journeyActContracts.js`.
class JourneyActContract {
  const JourneyActContract({
    required this.taskId,
    required this.milestoneKey,
    required this.command,
    required this.proofHint,
  });

  final String taskId;

  /// Key on `users/{uid}.relocationMilestones`.
  final String milestoneKey;

  /// One clear instruct-to-act line (LLM fuel).
  final String command;

  /// What the member must reply with to unlock the gate.
  final String proofHint;
}

const kJourneyActContracts = <String, JourneyActContract>{
  's3-tb-test': JourneyActContract(
    taskId: 's3-tb-test',
    milestoneKey: 'tb_test',
    command:
        'Book at an approved clinic (or confirm you do not need a TB test); '
        'reply here with the appointment date and time, or say you are not required.',
    proofHint: 'appointment date/time, or not-required confirmation',
  ),
  's3-flights-book': JourneyActContract(
    taskId: 's3-flights-book',
    milestoneKey: 'flight',
    command:
        'Book or hold your flight; reply here with the travel date or booking reference.',
    proofHint: 'travel date or booking reference',
  ),
  's3-ng-visa-appointment': JourneyActContract(
    taskId: 's3-ng-visa-appointment',
    milestoneKey: 'vac_biometrics',
    command:
        'Book your biometrics appointment on the official site; reply here with the date and time.',
    proofHint: 'appointment date/time',
  ),
};

JourneyActContract? journeyActContractFor(String? taskId) {
  if (taskId == null || taskId.isEmpty) return null;
  return kJourneyActContracts[taskId];
}

/// True when milestone status unlocks act-step completion.
bool journeyActMilestoneSatisfied(String? status) {
  final s = (status ?? '').trim().toLowerCase();
  return s == 'booked' || s == 'done';
}
