import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/services/reputation_scoring.dart';
import 'package:gudgide/services/workspace_service.dart';
import 'package:gudgide/widgets/profile_photo_avatar.dart';

/// Gamification Center — progress ring, impact metrics, pin up to 3 badges.
///
/// Why: Journey Axis A badges are available today; Axis B reputation fills once
/// peer/AI trust engine ships on Tier 1 chat.
class PlayerCardSheet extends StatefulWidget {
  const PlayerCardSheet({
    super.key,
    required this.session,
    this.photoBytes,
  });

  final SessionState session;
  final Uint8List? photoBytes;

  static Future<void> open(
    BuildContext context, {
    required SessionState session,
    Uint8List? photoBytes,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => PlayerCardSheet(
        session: session,
        photoBytes: photoBytes,
      ),
    );
  }

  @override
  State<PlayerCardSheet> createState() => _PlayerCardSheetState();
}

class _PlayerCardSheetState extends State<PlayerCardSheet> {
  late List<String> _pinned;

  @override
  void initState() {
    super.initState();
    _pinned = List<String>.from(widget.session.profile.pinnedBadgeIds);
  }

  List<BadgeDefinition> get _allBadges => dualAxisBadges(
        journeyBadges: widget.session.badges,
        reputationBadgeIds: widget.session.profile.reputationBadgeIds,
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

        return SafeArea(
          child: Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              bottom: MediaQuery.viewInsetsOf(context).bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Community Player Card',
                    style: textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Journey milestones and help-others reputation — '
                    'status that can eventually unlock real platform utility.',
                    style: textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Center(
                    child: SizedBox(
                      width: 132,
                      height: 132,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox(
                            width: 132,
                            height: 132,
                            child: CircularProgressIndicator(
                              value: progress <= 0 ? 0.02 : progress,
                              strokeWidth: 8,
                              backgroundColor:
                                  scheme.surfaceContainerHighest,
                              color: GudGideColors.goldBright,
                            ),
                          ),
                          ProfilePhotoAvatar(
                            photoUrl: profile.profilePhotoUrl,
                            photoBytes: widget.photoBytes,
                            radius: 48,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    name,
                    textAlign: TextAlign.center,
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Level ${rep.level} · $tierLabel · '
                    'Trust ${rep.trustScore.toStringAsFixed(rep.trustScore == rep.trustScore.roundToDouble() ? 0 : 1)}%',
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  StreamBuilder<WorkspaceMetaState>(
                    stream: WorkspaceService().watchMeta(),
                    builder: (context, snap) {
                      final meta = snap.data;
                      if (meta == null ||
                          (meta.consistencyStreak <= 0 && !meta.streakPaused)) {
                        return const SizedBox.shrink();
                      }
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          meta.streakPaused
                              ? 'Workspace streak paused · was ${meta.consistencyStreak} days'
                              : 'Workspace consistency streak · ${meta.consistencyStreak} days',
                          textAlign: TextAlign.center,
                          style: textTheme.bodySmall?.copyWith(
                            color: meta.streakPaused
                                ? scheme.error
                                : GudGideColors.goldBright,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 4),
                  Text(
                    toNext == 0
                        ? 'Sovereign tier unlocked'
                        : '$toNext pts to next tier · ${rep.points} total',
                    textAlign: TextAlign.center,
                    style: textTheme.labelMedium?.copyWith(
                      color: GudGideColors.primary,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text('Impact', style: textTheme.titleSmall),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _MetricChip(
                        label: 'Helped',
                        value: '${rep.helpedMembersEstimate}',
                        hint: 'diaspora members',
                      ),
                      _MetricChip(
                        label: 'Hours saved',
                        value: '~${rep.hoursSavedEstimate}',
                        hint: 'estimated',
                      ),
                      _MetricChip(
                        label: 'AI accuracy',
                        value: rep.aiAuditedCount == 0
                            ? '—'
                            : '${rep.aiAccuracyPercent.round()}%',
                        hint: 'verified answers',
                      ),
                    ],
                  ),
                  if (rep.points == 0) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest
                            .withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'Community reputation starts at zero. Helpful answers '
                        'in group chat (coming with multi-user rooms) will earn '
                        'peer votes and AI verification — never penalties for '
                        'honest mistakes.',
                        style: textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  Text(
                    'Pinned badges (${_pinned.length}/3)',
                    style: textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  if (pinnedDefs.isEmpty)
                    Text(
                      'Tap a badge below to pin it on your shelf.',
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final b in pinnedDefs)
                          _BadgeChip(
                            badge: b,
                            pinned: true,
                            onTap: () => _togglePin(b),
                          ),
                      ],
                    ),
                  const SizedBox(height: 20),
                  Text('Tier unlocks', style: textTheme.titleSmall),
                  const SizedBox(height: 8),
                  _UnlockTile(
                    locked: rep.tier == ReputationTier.member,
                    title: 'Silver · themes + question priority',
                    body: rep.tier == ReputationTier.member
                        ? 'Reach 50 reputation points.'
                        : 'Unlocked — pick a profile accent and your room questions get priority.',
                    trailing: rep.tier == ReputationTier.member
                        ? null
                        : DropdownButton<String>(
                            value: profile.profileAccent,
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
                              await AuthService()
                                  .persistProfile(widget.session);
                              setState(() {});
                            },
                          ),
                  ),
                  _UnlockTile(
                    locked: rep.tier != ReputationTier.gold &&
                        rep.tier != ReputationTier.sovereign,
                    title: 'Gold · ask a human advisor',
                    body: (rep.tier == ReputationTier.gold ||
                            rep.tier == ReputationTier.sovereign)
                        ? 'Unlocked — use the support icon in Chat to reach an advisor.'
                        : 'Reach 250 points for direct advisor support.',
                  ),
                  _UnlockTile(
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
                                  mentorshipTitle: cur.mentorshipTitle.isEmpty
                                      ? '1:1 mentorship'
                                      : cur.mentorshipTitle,
                                  mentorshipRateLabel:
                                      cur.mentorshipRateLabel.isEmpty
                                          ? 'From £49'
                                          : cur.mentorshipRateLabel,
                                  mentorshipBlurb: cur.mentorshipBlurb.isEmpty
                                      ? 'CV review, interview prep, corridor coaching.'
                                      : cur.mentorshipBlurb,
                                ),
                              );
                              await AuthService()
                                  .persistProfile(widget.session);
                              setState(() {});
                            },
                          ),
                  ),
                  if (profile.mentorshipListingActive) ...[
                    const SizedBox(height: 8),
                    Text(
                      '${profile.mentorshipTitle} · ${profile.mentorshipRateLabel}\n'
                      '${profile.mentorshipBlurb}\n'
                      'Platform fee: 10% (payouts coming soon — interest listing is live).',
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  Text('Badge shelf', style: textTheme.titleSmall),
                  const SizedBox(height: 4),
                  Text(
                    'Journey = “I did it”. Reputation = “I help others”.',
                    style: textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (badges.isEmpty)
                    Text(
                      'Complete Journey stages to earn your first milestone badges.',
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
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _UnlockTile extends StatelessWidget {
  const _UnlockTile({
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(
          locked ? Icons.lock_outline : Icons.lock_open,
          color: locked ? scheme.onSurfaceVariant : GudGideColors.success,
        ),
        title: Text(title),
        subtitle: Text(body),
        trailing: trailing,
      ),
    );
  }
}

class _MetricChip extends StatelessWidget {
  const _MetricChip({
    required this.label,
    required this.value,
    required this.hint,
  });

  final String label;
  final String value;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      width: 110,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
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
      avatar: Icon(
        isJourney ? Icons.flag_outlined : Icons.volunteer_activism_outlined,
        size: 16,
        color: pinned ? scheme.onSecondaryContainer : scheme.primary,
      ),
      label: Text(
        '${isJourney ? 'Journey' : 'Rep'} · ${badge.label}',
      ),
      selectedColor: scheme.secondaryContainer,
      checkmarkColor: scheme.onSecondaryContainer,
    );
  }
}
