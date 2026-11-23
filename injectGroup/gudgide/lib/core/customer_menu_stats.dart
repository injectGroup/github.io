/// Per-shell-menu ops rollup for Admin customer dossier.
///
/// Menus match member shell tabs: Chat · Discover · Journey · Workspace · Profile.
library;

/// One shell menu's headline + detail stats from `getCustomerSafe.menus`.
class CustomerMenuStats {
  const CustomerMenuStats({
    required this.id,
    required this.title,
    required this.headline,
    required this.detail,
    this.subStats = const [],
  });

  final String id;
  final String title;
  final String headline;
  final String detail;
  final List<CustomerMenuSubStat> subStats;
}

class CustomerMenuSubStat {
  const CustomerMenuSubStat({
    required this.label,
    required this.value,
    this.section = '',
  });

  final String label;
  final String value;

  /// Optional submenu grouping (e.g. Safety · Reputation).
  final String section;
}

/// Builds five menu scorecards from the callable `menus` map (+ legacy fields).
abstract final class CustomerMenuStatsBuilder {
  static List<CustomerMenuStats> fromPayload({
    required Map<String, dynamic> menus,
    required int openFlags,
    required int openEscalations,
    required int openFeedback,
    required int workspaceStreak,
    required bool workspaceFallingBehind,
    required int reputationPoints,
    required int identityLevel,
    required String planTier,
    required String corridor,
    required String journeyActiveStageId,
    required String journeyPathway,
    required String journeyReadiness,
    required int relocationGapCount,
    required bool emailVerified,
    required int banStrikes,
    required bool banned,
    required String accountStatus,
  }) {
    final chat = _map(menus['chat']);
    final discover = _map(menus['discover']);
    final journey = _map(menus['journey']);
    final workspace = _map(menus['workspace']);
    final profile = _map(menus['profile']);

    final flags = _int(chat['openFlags'], openFlags);
    final esc = _int(chat['openEscalations'], openEscalations);
    final rep = _int(chat['reputationPoints'], reputationPoints);
    final trust = chat['trustScore'];
    final level = chat['level'];
    final openSafety = flags + esc;

    final saved = _int(discover['savedListings'], 0);
    final nearMe = discover['nearMeAnchor'] == true;

    final stage = _str(
      journey['activeStageId'],
      fallback: journeyActiveStageId,
    );
    final pathway = _str(journey['pathway'], fallback: journeyPathway);
    final readiness = _str(
      journey['readinessStage'],
      fallback: journeyReadiness,
    );
    final completed = _int(journey['completedStages'], 0);
    final badges = _int(journey['badgeCount'], 0);
    final tasks = _int(journey['taskCount'], 0);
    final relocGaps = _int(journey['relocationGapCount'], relocationGapCount);

    final streak = _int(workspace['streak'], workspaceStreak);
    final behind = workspace['fallingBehind'] == true || workspaceFallingBehind;
    final notes = _int(workspace['notesCount'], 0);
    final docs = _int(workspace['documentsCount'], 0);
    final goals = _int(workspace['goalsCount'], 0);

    final identity = _int(profile['identityLevel'], identityLevel);
    final plan = _str(profile['planTier'], fallback: planTier).toLowerCase() ==
            'plus'
        ? 'Plus'
        : 'Free';
    final corr = _str(profile['corridor'], fallback: corridor).toUpperCase();
    final feedback = _int(profile['openFeedback'], openFeedback);
    final verified = profile['emailVerified'] == true || emailVerified;
    final strikes = _int(profile['banStrikes'], banStrikes);
    final isBanned = profile['banned'] == true || banned;
    final status = _str(
      profile['accountStatus'],
      fallback: accountStatus.isEmpty ? 'active' : accountStatus,
    );

    return [
      CustomerMenuStats(
        id: 'chat',
        title: 'Chat',
        headline: openSafety == 0 ? '$rep pts' : '$openSafety open',
        detail: openSafety == 0
            ? 'Reputation · no open safety'
            : '$flags flags · $esc escalations',
        subStats: [
          CustomerMenuSubStat(
            section: 'Safety',
            label: 'Open flags',
            value: '$flags',
          ),
          CustomerMenuSubStat(
            section: 'Safety',
            label: 'Open escalations',
            value: '$esc',
          ),
          CustomerMenuSubStat(
            section: 'Reputation',
            label: 'Points',
            value: '$rep',
          ),
          if (level is num)
            CustomerMenuSubStat(
              section: 'Reputation',
              label: 'Level',
              value: '${level.round()}',
            ),
          if (trust is num)
            CustomerMenuSubStat(
              section: 'Reputation',
              label: 'Trust',
              value: '${trust.round()}%',
            ),
          if (_str(chat['tier']).isNotEmpty)
            CustomerMenuSubStat(
              section: 'Reputation',
              label: 'Tier',
              value: _str(chat['tier']),
            ),
          CustomerMenuSubStat(
            section: 'Reputation',
            label: 'Helpful reactions',
            value: '${_int(chat['helpfulCount'], 0)}',
          ),
          CustomerMenuSubStat(
            section: 'Reputation',
            label: 'AI verified answers',
            value: '${_int(chat['aiVerifiedCount'], 0)}',
          ),
        ].where((s) => s.label.isNotEmpty && s.value.isNotEmpty).toList(),
      ),
      CustomerMenuStats(
        id: 'discover',
        title: 'Discover',
        headline: '$saved saved',
        detail: nearMe ? 'Near Me anchor set' : 'No Near Me anchor',
        subStats: [
          CustomerMenuSubStat(
            section: 'Listings',
            label: 'Saved favourites',
            value: '$saved',
          ),
          CustomerMenuSubStat(
            section: 'Near Me',
            label: 'Location anchor',
            value: nearMe ? 'Set' : 'Not set',
          ),
        ],
      ),
      CustomerMenuStats(
        id: 'journey',
        title: 'Journey',
        headline: completed > 0 ? '$completed stages' : (stage.isEmpty ? '—' : stage),
        detail: [
          if (pathway.isNotEmpty) pathway,
          if (readiness.isNotEmpty) readiness,
        ].join(' · ').ifEmpty('No journey yet'),
        subStats: [
          CustomerMenuSubStat(
            section: 'Progress',
            label: 'Active stage',
            value: stage.isEmpty ? '—' : stage,
          ),
          CustomerMenuSubStat(
            section: 'Progress',
            label: 'Pathway',
            value: pathway.isEmpty ? '—' : pathway,
          ),
          CustomerMenuSubStat(
            section: 'Progress',
            label: 'Readiness',
            value: readiness.isEmpty ? '—' : readiness,
          ),
          CustomerMenuSubStat(
            section: 'Progress',
            label: 'Stages completed',
            value: '$completed',
          ),
          CustomerMenuSubStat(
            section: 'Progress',
            label: 'Active stages',
            value: '${_int(journey['activeStages'], 0)}',
          ),
          CustomerMenuSubStat(
            section: 'Tasks & badges',
            label: 'Tasks on file',
            value: '$tasks',
          ),
          CustomerMenuSubStat(
            section: 'Tasks & badges',
            label: 'Journey badges',
            value: '$badges',
          ),
          CustomerMenuSubStat(
            section: 'Relocation gaps',
            label: 'Companion fields filled',
            value: '$relocGaps',
          ),
        ],
      ),
      CustomerMenuStats(
        id: 'workspace',
        title: 'Workspace',
        headline: '$streak streak',
        detail: behind ? 'Falling behind' : 'On track',
        subStats: [
          CustomerMenuSubStat(
            section: 'Rhythm',
            label: 'Consistency streak',
            value: '$streak',
          ),
          CustomerMenuSubStat(
            section: 'Rhythm',
            label: 'Falling behind',
            value: behind ? 'Yes' : 'No',
          ),
          CustomerMenuSubStat(
            section: 'Vault',
            label: 'Notes',
            value: '$notes',
          ),
          CustomerMenuSubStat(
            section: 'Vault',
            label: 'Documents',
            value: '$docs',
          ),
          CustomerMenuSubStat(
            section: 'Vault',
            label: 'Goals',
            value: '$goals',
          ),
        ],
      ),
      CustomerMenuStats(
        id: 'profile',
        title: 'Profile',
        headline: '$identity%',
        detail: '$plan · ${corr.isEmpty ? '—' : corr}',
        subStats: [
          CustomerMenuSubStat(
            section: 'Account',
            label: 'Identity completion',
            value: '$identity%',
          ),
          CustomerMenuSubStat(
            section: 'Account',
            label: 'Plan',
            value: plan,
          ),
          CustomerMenuSubStat(
            section: 'Account',
            label: 'Corridor',
            value: corr.isEmpty ? '—' : corr,
          ),
          CustomerMenuSubStat(
            section: 'Account',
            label: 'Email verified',
            value: verified ? 'Yes' : 'No',
          ),
          CustomerMenuSubStat(
            section: 'Account',
            label: 'Status',
            value: status,
          ),
          CustomerMenuSubStat(
            section: 'Account',
            label: 'Banned',
            value: isBanned ? 'Yes' : 'No',
          ),
          CustomerMenuSubStat(
            section: 'Account',
            label: 'Ban strikes',
            value: '$strikes',
          ),
          CustomerMenuSubStat(
            section: 'Queues',
            label: 'Open feedback',
            value: '$feedback',
          ),
          CustomerMenuSubStat(
            section: 'On file (anonymised)',
            label: 'Phone',
            value: profile['phoneOnFile'] == true ? 'Yes' : 'No',
          ),
          CustomerMenuSubStat(
            section: 'On file (anonymised)',
            label: 'Address',
            value: profile['addressOnFile'] == true ? 'Yes' : 'No',
          ),
          CustomerMenuSubStat(
            section: 'On file (anonymised)',
            label: 'ID document',
            value: profile['idDocOnFile'] == true ? 'Yes' : 'No',
          ),
          CustomerMenuSubStat(
            section: 'On file (anonymised)',
            label: 'Photo',
            value: profile['photoOnFile'] == true ? 'Yes' : 'No',
          ),
          CustomerMenuSubStat(
            section: 'Onboarding',
            label: 'Shell tour complete',
            value: profile['shellTourComplete'] == true ? 'Yes' : 'No',
          ),
        ],
      ),
    ];
  }

  static Map<String, dynamic> _map(dynamic raw) =>
      raw is Map ? Map<String, dynamic>.from(raw) : const {};

  static int _int(dynamic v, int fallback) =>
      v is num ? v.toInt() : fallback;

  static String _str(dynamic v, {String fallback = ''}) {
    final s = '${v ?? ''}'.trim();
    return s.isEmpty ? fallback : s;
  }
}

extension on String {
  String ifEmpty(String other) => trim().isEmpty ? other : this;
}
