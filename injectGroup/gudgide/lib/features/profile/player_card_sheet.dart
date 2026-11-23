import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:gudgide/core/feature_flags.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/core/public_profile.dart';
import 'package:gudgide/services/community_chat_service.dart';
import 'package:gudgide/services/public_profile_service.dart';
import 'package:gudgide/services/reputation_scoring.dart';
import 'package:gudgide/services/workspace_service.dart';
import 'package:gudgide/widgets/app_sheet_header.dart';
import 'package:gudgide/widgets/profile_photo_avatar.dart';

/// Gamification Center — progress ring, impact metrics, pin up to 3 badges.
///
/// Why: Journey Axis A badges are available today; Axis B reputation fills once
/// peer/AI trust engine ships on Tier 1 chat. Sheet needs an explicit back
/// control and a composed hero so it reads as a card, not a flat chip list.
class PlayerCardSheet extends StatefulWidget {
  const PlayerCardSheet({
    super.key,
    required this.session,
    this.photoBytes,
    this.scrollToBadges = false,
  });

  final SessionState session;
  final Uint8List? photoBytes;

  /// When true, scrolls to the badge shelf after open (stage congrats CTA).
  final bool scrollToBadges;

  static Future<void> open(
    BuildContext context, {
    required SessionState session,
    Uint8List? photoBytes,
    bool scrollToBadges = false,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: false,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final height = MediaQuery.sizeOf(ctx).height;
        return SizedBox(
          height: height * 0.94,
          child: PlayerCardSheet(
            session: session,
            photoBytes: photoBytes,
            scrollToBadges: scrollToBadges,
          ),
        );
      },
    );
  }

  @override
  State<PlayerCardSheet> createState() => _PlayerCardSheetState();
}

class _PlayerCardSheetState extends State<PlayerCardSheet> {
  late List<String> _pinned;
  final GlobalKey _badgesKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _pinned = List<String>.from(widget.session.profile.pinnedBadgeIds);
    if (widget.scrollToBadges) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _jumpToBadges());
    }
  }

  void _jumpToBadges() {
    final ctx = _badgesKey.currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
      alignment: 0.08,
    );
  }

  List<BadgeDefinition> get _allBadges => dualAxisBadges(
    journeyBadges: widget.session.badges,
    reputationBadgeIds: widget.session.profile.reputationBadgeIds,
    shelfOnly: true,
  );

  Future<void> _togglePin(BadgeDefinition badge) async {
    setState(() {
      if (_pinned.contains(badge.id)) {
        _pinned.remove(badge.id);
      } else if (_pinned.length < 3) {
        _pinned.add(badge.id);
      }
    });
    widget.session.patchProfile(
      (cur) => cur.copyWith(pinnedBadgeIds: List<String>.from(_pinned)),
    );
    await AuthService().persistProfile(widget.session);
  }

  void _close() => Navigator.of(context).maybePop();

  /// Why: badges are easy to ignore without a one-tap “what is this for?” hint.
  Future<void> _showBadgesHint(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (ctx) {
        final textTheme = Theme.of(ctx).textTheme;
        return AlertDialog(
          title: const Text('What are badges for?'),
          content: SingleChildScrollView(
            child: Text(
              'Badges mark real progress on your relocation path and how you '
              'help others in the community.\n\n'
              '• Journey medals — stage completes and lifetime milestones '
              '(“I did it”). Task checkpoints stay on the Journey stage list.\n'
              '• Reputation badges — earned when peers and AI verify helpful '
              'answers (“I help others”).\n\n'
              'Pin up to three so they show on your Progress Card and in chat. '
              'Higher reputation unlocks themes and community perks.',
              style: textTheme.bodyMedium?.copyWith(height: 1.4),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Got it'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.session,
      builder: (context, _) {
        final scheme = Theme.of(context).colorScheme;
        final textTheme = Theme.of(context).textTheme;
        final profile = widget.session.profile;
        final rep = profile.reputation;
        final name = profile.fullLegalName.trim().isEmpty
            ? 'Your community card'
            : profile.fullLegalName.trim();
        final progress = progressInCurrentTier(rep.points);
        final toNext = pointsToNextTier(rep.points);
        final tierLabel = reputationTierLabel(rep.tier);
        final badges = _allBadges;
        final pinnedDefs = badges
            .where((b) => _pinned.contains(b.id))
            .toList(growable: false);
        final trustRaw = formatTrustDisplay(
          trustScore: rep.trustScore,
          helpfulCount: rep.helpfulCount,
          aiVerifiedCount: rep.aiVerifiedCount,
        );
        final trustDisplay = trustDisplayIsBuilding(trustRaw)
            ? 'Building'
            : '$trustRaw%';

        return Material(
          color: scheme.surface,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppSheetHeader(
                title: 'Progress Card',
                subtitle: 'Journey milestones & community reputation',
                onBack: _close,
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    4,
                    20,
                    MediaQuery.viewInsetsOf(context).bottom + 28,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _HeroPanel(
                        name: name,
                        photoUrl: profile.profilePhotoUrl,
                        photoBytes: widget.photoBytes,
                        progress: progress,
                        level: rep.level,
                        tierLabel: tierLabel,
                        trustDisplay: trustDisplay,
                        pointsLabel: toNext == 0
                            ? 'Sovereign tier unlocked · ${rep.points} pts'
                            : '$toNext pts to next tier · ${rep.points} total',
                        streak: StreamBuilder<WorkspaceMetaState>(
                          stream: WorkspaceService().watchMeta(),
                          builder: (context, snap) {
                            final meta = snap.data;
                            if (meta == null ||
                                (meta.consistencyStreak <= 0 &&
                                    !meta.streakPaused)) {
                              return const SizedBox.shrink();
                            }
                            return Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: _StreakBanner(
                                paused: meta.streakPaused,
                                days: meta.consistencyStreak,
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 20),
                      _SectionLabel(
                        title: 'Impact',
                        subtitle: 'Community help signals from your card',
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _MetricTile(
                              icon: GudgideIcon.handshake,
                              label: 'Helped',
                              value: '${rep.helpedMembersEstimate}',
                              hint: 'members',
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _MetricTile(
                              icon: GudgideIcon.schedule,
                              label: 'Hours saved',
                              value: '~${rep.hoursSavedEstimate}',
                              hint: 'estimated',
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _MetricTile(
                              icon: GudgideIcon.verified,
                              label: 'AI accuracy',
                              value: rep.aiAuditedCount == 0
                                  ? '—'
                                  : '${rep.aiAccuracyPercent.round()}%',
                              hint: 'verified',
                            ),
                          ),
                        ],
                      ),
                      if (rep.points == 0) ...[
                        const SizedBox(height: 12),
                        _InfoCallout(
                          text:
                              'Community reputation starts at zero. Helpful answers '
                              'in group chat (coming with multi-user rooms) will earn '
                              'peer votes and AI verification — never penalties for '
                              'honest mistakes.',
                        ),
                      ],
                      const SizedBox(height: 22),
                      _SectionLabel(
                        title: 'Pinned badges',
                        subtitle:
                            '${_pinned.length}/3 · other members see these on your card',
                        onInfo: () => _showBadgesHint(context),
                      ),
                      const SizedBox(height: 10),
                      _PinnedShelf(pinned: pinnedDefs, onUnpin: _togglePin),
                      const SizedBox(height: 22),
                      _SectionLabel(
                        title: 'Tier unlocks',
                        subtitle: 'Rewards that grow with reputation',
                      ),
                      const SizedBox(height: 10),
                      _UnlockCard(
                        locked: rep.tier == ReputationTier.member,
                        title: 'Silver · themes + question priority',
                        body: rep.tier == ReputationTier.member
                            ? 'Reach 50 reputation points.'
                            : 'Unlocked — pick a profile accent and your room questions get priority.',
                        trailing: rep.tier == ReputationTier.member
                            ? null
                            : DropdownButton<String>(
                                value: profile.profileAccent,
                                underline: const SizedBox.shrink(),
                                items: const [
                                  DropdownMenuItem(
                                    value: 'standard',
                                    child: Text('Standard'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'goldWash',
                                    child: Text('Gold wash'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'sage',
                                    child: Text('Sage'),
                                  ),
                                ],
                                onChanged: (v) async {
                                  if (v == null) return;
                                  widget.session.patchProfile(
                                    (cur) => cur.copyWith(profileAccent: v),
                                  );
                                  await AuthService().persistProfile(
                                    widget.session,
                                  );
                                  setState(() {});
                                },
                              ),
                      ),
                      // Why: human advisor support and paid mentorship are hidden in v1
                      // (FeatureFlags.advisors) until the Apple gate is passed.
                      if (FeatureFlags.advisors) ...[
                        _UnlockCard(
                          locked:
                              rep.tier != ReputationTier.gold &&
                              rep.tier != ReputationTier.sovereign,
                          title: 'Gold · ask a human advisor',
                          body:
                              (rep.tier == ReputationTier.gold ||
                                  rep.tier == ReputationTier.sovereign)
                              ? 'Unlocked — use the support icon in Chat to reach an advisor.'
                              : 'Reach 250 points for direct advisor support.',
                        ),
                        _UnlockCard(
                          locked: rep.tier != ReputationTier.sovereign,
                          title: 'Sovereign · Verified Partner listing',
                          body: rep.tier == ReputationTier.sovereign
                              ? 'List paid 1:1 mentorship (Gudgide 10% platform cut when payouts go live).'
                              : 'Reach 1,000 points for Verified Partner status.',
                          trailing: rep.tier != ReputationTier.sovereign
                              ? null
                              : Switch(
                                  value: profile.mentorshipListingActive,
                                  onChanged: (v) async {
                                    widget.session.patchProfile(
                                      (cur) => cur.copyWith(
                                        mentorshipListingActive: v,
                                        mentorshipTitle:
                                            cur.mentorshipTitle.isEmpty
                                            ? '1:1 mentorship'
                                            : cur.mentorshipTitle,
                                        mentorshipRateLabel:
                                            cur.mentorshipRateLabel.isEmpty
                                            ? 'From £49'
                                            : cur.mentorshipRateLabel,
                                        mentorshipBlurb:
                                            cur.mentorshipBlurb.isEmpty
                                            ? 'CV review, interview prep, corridor coaching.'
                                            : cur.mentorshipBlurb,
                                      ),
                                    );
                                    await AuthService().persistProfile(
                                      widget.session,
                                    );
                                    setState(() {});
                                  },
                                ),
                        ),
                        if (profile.mentorshipListingActive) ...[
                          const SizedBox(height: 4),
                          _InfoCallout(
                            text:
                                '${profile.mentorshipTitle} · ${profile.mentorshipRateLabel}\n'
                                '${profile.mentorshipBlurb}\n'
                                'Platform fee: 10% (payouts coming soon — interest listing is live).',
                          ),
                        ],
                      ],
                      const SizedBox(height: 22),
                      KeyedSubtree(
                        key: _badgesKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                      _SectionLabel(
                        title: 'Badge shelf',
                        subtitle:
                            'Stage & lifetime medals (“I did it”) · reputation (“I help others”).',
                        onInfo: () => _showBadgesHint(context),
                      ),
                      const SizedBox(height: 10),
                      if (badges.isEmpty)
                        Text(
                          'Finish a Journey stage to earn your first medal.',
                          style: textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        )
                      else
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final b in badges)
                              _BadgeChip(
                                badge: b,
                                pinned: _pinned.contains(b.id),
                                onTap: () => _togglePin(b),
                              ),
                          ],
                        ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Read-only card for another community member.
///
/// Shows that member's [PublicProfile] (server-written allowlist, see
/// docs/design/public-profile.md). Until it loads, or when none exists (never
/// published, banned, left, offline), it shows the [AuthorNametag] stored on the
/// message the viewer tapped — never the viewer's own data. Pins, tier unlocks
/// and listing controls stay on the owner's [PlayerCardSheet].
class MemberCardSheet extends StatefulWidget {
  const MemberCardSheet({
    super.key,
    required this.authorId,
    required this.nametag,
    required this.profiles,
    this.nametagVerified = false,
    this.onReply,
    this.onReport,
  });

  final String authorId;
  final AuthorNametag nametag;
  final PublicProfileService profiles;

  /// Whether the server stamped [nametag] (`RoomMessage.nametagVerified`). If
  /// not, only its name and photo are shown while there is no public profile:
  /// its level, tier, trust and badge are the author's own unchecked claims.
  final bool nametagVerified;

  /// Chat actions for the message this card was opened from. Null hides them.
  final VoidCallback? onReply;
  final VoidCallback? onReport;

  static Future<void> open(
    BuildContext context, {
    required String authorId,
    required AuthorNametag nametag,
    required PublicProfileService profiles,
    bool nametagVerified = false,
    VoidCallback? onReply,
    VoidCallback? onReport,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: false,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final height = MediaQuery.sizeOf(ctx).height;
        return SizedBox(
          height: height * 0.9,
          child: MemberCardSheet(
            authorId: authorId,
            nametag: nametag,
            profiles: profiles,
            nametagVerified: nametagVerified,
            onReply: onReply,
            onReport: onReport,
          ),
        );
      },
    );
  }

  @override
  State<MemberCardSheet> createState() => _MemberCardSheetState();
}

class _MemberCardSheetState extends State<MemberCardSheet> {
  late final Future<PublicProfile?> _profile = widget.profiles.fetch(
    widget.authorId,
  );

  void _close() => Navigator.of(context).maybePop();

  /// Close the card first so the chat's own sheet or composer takes focus.
  void _then(VoidCallback action) {
    Navigator.of(context).pop();
    action();
  }

  static String _trustChipLabel({
    required double trust,
    required int helpfulCount,
    required int aiVerifiedCount,
  }) {
    final raw = formatTrustDisplay(
      trustScore: trust,
      helpfulCount: helpfulCount,
      aiVerifiedCount: aiVerifiedCount,
    );
    return trustDisplayIsBuilding(raw) ? 'Building' : '$raw%';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSheetHeader(
            title: 'Member card',
            subtitle: 'Community reputation',
            onBack: _close,
          ),
          Expanded(
            child: FutureBuilder<PublicProfile?>(
              future: _profile,
              builder: (context, snap) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                child: _body(context, snap.data),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, PublicProfile? profile) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final tag = widget.nametag;
    final claimsTrusted = profile != null || widget.nametagVerified;

    final badgeIds = profile == null
        ? [
            if (claimsTrusted && (tag.topBadge ?? '').trim().isNotEmpty)
              tag.topBadge!.trim(),
          ]
        : profile.pinnedBadgeIds.isNotEmpty
        ? profile.pinnedBadgeIds
        : [if (profile.topBadgeId != null) profile.topBadgeId!];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _HeroPanel(
          name: profile?.displayName ?? tag.displayName,
          photoUrl: profile?.photoUrl ?? tag.photoUrl,
          photoBytes: null,
          level: claimsTrusted ? profile?.level ?? tag.level : null,
          tierLabel: claimsTrusted
              ? reputationTierLabel(profile?.tier ?? tag.tier)
              : null,
          trustDisplay: claimsTrusted
              ? _trustChipLabel(
                  trust: profile?.trustScore ?? tag.trustScore,
                  helpfulCount:
                      profile?.helpfulCount ?? tag.helpfulCount,
                  aiVerifiedCount: tag.aiVerifiedCount,
                )
              : null,
          // Why: points are only known from the public profile; the nametag
          // snapshot has none, so the tier ring is left out rather than empty.
          progress: profile == null
              ? null
              : progressInCurrentTier(profile.points),
          pointsLabel: profile == null
              ? null
              : pointsToNextTier(profile.points) == 0
              ? 'Sovereign tier unlocked · ${profile.points} pts'
              : '${pointsToNextTier(profile.points)} pts to next tier · '
                    '${profile.points} total',
        ),
        if (profile != null) ...[
          const SizedBox(height: 20),
          const _SectionLabel(
            title: 'Impact',
            subtitle: 'Community help signals from this member',
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _MetricTile(
                  icon: GudgideIcon.handshake,
                  label: 'Helped',
                  value: '${profile.helpedMembersEstimate}',
                  hint: 'members',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MetricTile(
                  icon: GudgideIcon.schedule,
                  label: 'Hours saved',
                  value: '~${profile.hoursSavedEstimate}',
                  hint: 'estimated',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MetricTile(
                  icon: GudgideIcon.verified,
                  label: 'AI accuracy',
                  value: profile.aiAuditedCount == 0
                      ? '—'
                      : '${profile.aiAccuracyPercent.round()}%',
                  hint: 'verified',
                ),
              ),
            ],
          ),
        ],
        if (badgeIds.isNotEmpty) ...[
          const SizedBox(height: 22),
          _SectionLabel(
            title: 'Badges',
            subtitle: profile != null && profile.pinnedBadgeIds.isNotEmpty
                ? 'Pinned by this member'
                : 'Top badge',
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final id in badgeIds)
                _ReadOnlyBadge(
                  badge: reputationBadgeById(id) ?? journeyBadgeDefinition(id),
                ),
            ],
          ),
        ],
        if (widget.onReply != null || widget.onReport != null) ...[
          const SizedBox(height: 24),
          Row(
            children: [
              if (widget.onReply != null)
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () => _then(widget.onReply!),
                    icon: const AppIcon(GudgideIcon.reply, size: 18),
                    label: const Text('Reply'),
                  ),
                ),
              if (widget.onReply != null && widget.onReport != null)
                const SizedBox(width: 10),
              if (widget.onReport != null)
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _then(widget.onReport!),
                    icon: const AppIcon(GudgideIcon.flag, size: 18),
                    label: const Text('Report'),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Report also lets you block this member.',
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

class _ReadOnlyBadge extends StatelessWidget {
  const _ReadOnlyBadge({required this.badge});

  final BadgeDefinition badge;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isJourney = badge.axis == BadgeAxis.journey;
    return Chip(
      avatar: AppIcon(
        isJourney ? GudgideIcon.flag : GudgideIcon.volunteer,
        size: 16,
        color: scheme.primary,
      ),
      label: Text('${isJourney ? 'Journey' : 'Rep'} · ${badge.label}'),
      side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.55)),
    );
  }
}

class _HeroPanel extends StatelessWidget {
  const _HeroPanel({
    required this.name,
    required this.photoUrl,
    required this.photoBytes,
    this.level,
    this.tierLabel,
    this.trustDisplay,
    this.progress,
    this.pointsLabel,
    this.streak = const SizedBox.shrink(),
  });

  final String name;
  final String photoUrl;
  final Uint8List? photoBytes;

  /// Null on another member's card: their points are not public, so the tier
  /// ring and progress bar are left out rather than shown as an empty ring.
  final double? progress;

  /// Null when the data behind them is unverified (see [MemberCardSheet]).
  final int? level;
  final String? tierLabel;
  final String? trustDisplay;
  final String? pointsLabel;
  final Widget streak;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final shownProgress = progress;
    final ringValue = shownProgress == null
        ? null
        : (shownProgress <= 0 ? 0.02 : shownProgress.clamp(0.02, 1.0));
    final shownPointsLabel = pointsLabel;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            GudGideColors.accentCream.withValues(alpha: 0.95),
            scheme.surfaceContainerLow,
            GudGideColors.tertiaryContainerLight.withValues(alpha: 0.55),
          ],
          stops: const [0.0, 0.55, 1.0],
        ),
        border: Border.all(
          color: GudGideColors.goldBright.withValues(alpha: 0.28),
        ),
        boxShadow: [
          BoxShadow(
            color: GudGideColors.primary.withValues(alpha: 0.08),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          SizedBox(
            width: 148,
            height: 148,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (ringValue != null)
                  SizedBox(
                    width: 148,
                    height: 148,
                    child: CircularProgressIndicator(
                      value: ringValue,
                      strokeWidth: 9,
                      strokeCap: StrokeCap.round,
                      backgroundColor: scheme.surface.withValues(alpha: 0.7),
                      color: GudGideColors.goldBright,
                    ),
                  ),
                Container(
                  width: 118,
                  height: 118,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: scheme.surface.withValues(alpha: 0.9),
                      width: 3,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: scheme.shadow.withValues(alpha: 0.12),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: ProfilePhotoAvatar(
                    photoUrl: photoUrl,
                    photoBytes: photoBytes,
                    radius: 54,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            name,
            textAlign: TextAlign.center,
            style: textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              if (level != null)
                _IdentityChip(icon: GudgideIcon.shield, label: 'Level $level'),
              if (tierLabel != null)
                _IdentityChip(
                  icon: GudgideIcon.premium,
                  label: tierLabel!,
                  emphasize: true,
                ),
              if (trustDisplay != null)
                _IdentityChip(
                  icon: GudgideIcon.verifiedUser,
                  label: 'Trust $trustDisplay',
                ),
            ],
          ),
          if (ringValue != null && shownPointsLabel != null) ...[
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: ringValue,
                minHeight: 6,
                backgroundColor: scheme.surface.withValues(alpha: 0.75),
                color: GudGideColors.goldBright,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              shownPointsLabel,
              textAlign: TextAlign.center,
              style: textTheme.labelMedium?.copyWith(
                color: GudGideColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          streak,
        ],
      ),
    );
  }
}

class _IdentityChip extends StatelessWidget {
  const _IdentityChip({
    required this.icon,
    required this.label,
    this.emphasize = false,
  });

  final GudgideIcon icon;
  final String label;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = emphasize
        ? GudGideColors.goldBright.withValues(alpha: 0.18)
        : scheme.surface.withValues(alpha: 0.72);
    final fg = emphasize ? GudGideColors.primary : scheme.onSurface;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: emphasize
              ? GudGideColors.goldBright.withValues(alpha: 0.45)
              : scheme.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(icon, size: 15, color: fg),
          const SizedBox(width: 5),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium
                ?.copyWith(color: fg, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _StreakBanner extends StatelessWidget {
  const _StreakBanner({required this.paused, required this.days});

  final bool paused;
  final int days;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = paused ? scheme.error : GudGideColors.goldBright;
    final label = paused
        ? 'Workspace streak paused · was $days days'
        : 'Workspace consistency · $days days';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AppIcon(
            paused ? GudgideIcon.pause : GudgideIcon.fire,
            size: 16,
            color: color,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelMedium
                  ?.copyWith(color: color, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({
    required this.title,
    required this.subtitle,
    this.onInfo,
  });

  final String title;
  final String subtitle;
  final VoidCallback? onInfo;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (onInfo != null)
              IconButton(
                tooltip: 'About badges',
                onPressed: onInfo,
                visualDensity: VisualDensity.compact,
                icon: AppIcon(
                  GudgideIcon.info,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
        Text(
          subtitle,
          style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.hint,
  });

  final GudgideIcon icon;
  final String label;
  final String value;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppIcon(icon, size: 18, color: GudGideColors.primary),
          const SizedBox(height: 8),
          Text(
            label,
            style: textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          Text(
            hint,
            style: textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoCallout extends StatelessWidget {
  const _InfoCallout({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: scheme.onSurfaceVariant, height: 1.35),
      ),
    );
  }
}

class _PinnedShelf extends StatelessWidget {
  const _PinnedShelf({required this.pinned, required this.onUnpin});

  final List<BadgeDefinition> pinned;
  final Future<void> Function(BadgeDefinition badge) onUnpin;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    if (pinned.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: scheme.outlineVariant.withValues(alpha: 0.4),
            style: BorderStyle.solid,
          ),
        ),
        child: Row(
          children: [
            AppIcon(GudgideIcon.pin, size: 20, color: scheme.onSurfaceVariant),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Tap a badge below to pin it here (up to 3).',
                style: textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final b in pinned)
          _BadgeChip(badge: b, pinned: true, onTap: () => onUnpin(b)),
        for (var i = pinned.length; i < 3; i++)
          Container(
            width: 72,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: scheme.outlineVariant.withValues(alpha: 0.55),
              ),
            ),
            child: AppIcon(
              GudgideIcon.add,
              size: 16,
              color: scheme.onSurfaceVariant.withValues(alpha: 0.7),
            ),
          ),
      ],
    );
  }
}

class _UnlockCard extends StatelessWidget {
  const _UnlockCard({
    required this.locked,
    required this.title,
    required this.body,
    this.trailing,
  });

  final bool locked;
  final String title;
  final String body;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final accent = locked ? scheme.onSurfaceVariant : GudGideColors.success;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: locked
            ? scheme.surfaceContainerLow
            : GudGideColors.tertiaryContainerLight.withValues(alpha: 0.45),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: locked
                ? scheme.outlineVariant.withValues(alpha: 0.45)
                : GudGideColors.success.withValues(alpha: 0.28),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: AppIcon(
                  locked ? GudgideIcon.lock : GudgideIcon.lockOpen,
                  size: 18,
                  color: accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      body,
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 8), trailing!],
            ],
          ),
        ),
      ),
    );
  }
}

class _BadgeChip extends StatelessWidget {
  const _BadgeChip({
    required this.badge,
    required this.pinned,
    required this.onTap,
  });

  final BadgeDefinition badge;
  final bool pinned;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isJourney = badge.axis == BadgeAxis.journey;
    return FilterChip(
      selected: pinned,
      onSelected: (_) => onTap(),
      avatar: AppIcon(
        isJourney ? GudgideIcon.flag : GudgideIcon.volunteer,
        size: 16,
        color: pinned ? scheme.onSecondaryContainer : scheme.primary,
      ),
      label: Text('${isJourney ? 'Journey' : 'Rep'} · ${badge.label}'),
      selectedColor: scheme.secondaryContainer,
      checkmarkColor: scheme.onSecondaryContainer,
      side: BorderSide(
        color: pinned
            ? scheme.secondary.withValues(alpha: 0.35)
            : scheme.outlineVariant.withValues(alpha: 0.55),
      ),
    );
  }
}
