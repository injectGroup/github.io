import 'package:gudgide/services/reputation_scoring.dart';

/// What other members may see about a member: `publicProfiles/{uid}`.
///
/// Why: `users/{uid}` is owner/staff-only (identity PII). The
/// `syncPublicProfile` Cloud Function writes this allowlisted projection, and
/// clients can only read it. Field list and rationale:
/// docs/design/public-profile.md. Keep in step with functions/lib/publicProfile.js.
class PublicProfile {
  const PublicProfile({
    required this.displayName,
    this.photoUrl = '',
    this.level = 1,
    this.tier = ReputationTier.member,
    this.trustScore = 50,
    this.points = 0,
    this.helpfulCount = 0,
    this.helpedMembersEstimate = 0,
    this.hoursSavedEstimate = 0,
    this.aiAuditedCount = 0,
    this.aiAccuracyPercent = 0,
    this.pinnedBadgeIds = const [],
    this.topBadgeId,
  });

  final String displayName;
  final String photoUrl;
  final int level;
  final ReputationTier tier;
  final double trustScore;
  final int points;
  final int helpfulCount;
  final int helpedMembersEstimate;
  final int hoursSavedEstimate;
  final int aiAuditedCount;
  final double aiAccuracyPercent;
  final List<String> pinnedBadgeIds;
  final String? topBadgeId;

  /// Null when the member has no public card (never published, banned, left).
  static PublicProfile? fromFirestore(Map<String, dynamic>? data) {
    if (data == null) return null;
    final name = (data['displayName'] as String?)?.trim() ?? '';
    final pinned = data['pinnedBadgeIds'];
    return PublicProfile(
      displayName: name.isEmpty ? 'Member' : name,
      photoUrl: (data['photoUrl'] as String?) ?? '',
      level: (data['level'] as num?)?.toInt() ?? 1,
      tier: parseReputationTier(data['tier'] as String?),
      trustScore: (data['trustScore'] as num?)?.toDouble() ?? 50,
      points: (data['points'] as num?)?.toInt() ?? 0,
      helpfulCount: (data['helpfulCount'] as num?)?.toInt() ?? 0,
      helpedMembersEstimate:
          (data['helpedMembersEstimate'] as num?)?.toInt() ?? 0,
      hoursSavedEstimate: (data['hoursSavedEstimate'] as num?)?.toInt() ?? 0,
      aiAuditedCount: (data['aiAuditedCount'] as num?)?.toInt() ?? 0,
      aiAccuracyPercent: (data['aiAccuracyPercent'] as num?)?.toDouble() ?? 0,
      pinnedBadgeIds: pinned is List
          ? pinned.whereType<String>().toList(growable: false)
          : const [],
      topBadgeId: data['topBadgeId'] as String?,
    );
  }
}
