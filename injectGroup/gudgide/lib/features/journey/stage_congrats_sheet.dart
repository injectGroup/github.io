import 'package:flutter/material.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/features/profile/player_card_sheet.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/services/journey_service.dart';
import 'package:gudgide/services/reputation_scoring.dart';
import 'package:gudgide/widgets/app_sheet_header.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// Milestone celebration when a Journey stage flips to completed.
///
/// Why: snackbars bury the win; stage complete is a boundary event that should
/// show the medal, deep-link to Progress Card, and soft-ask for community share.
class StageCongratsSheet extends StatelessWidget {
  const StageCongratsSheet({
    super.key,
    required this.session,
    required this.progress,
    required this.stage,
    required this.medalLabel,
    required this.journeyService,
  });

  final SessionState session;
  final JourneyProgress progress;
  final JourneyStageDef stage;
  final String medalLabel;
  final JourneyService journeyService;

  static Future<void> open(
    BuildContext context, {
    required SessionState session,
    required JourneyProgress progress,
    required JourneyStageDef stage,
    required JourneyService journeyService,
  }) {
    final medal = stageCompleteMedalLabel(stage.number);
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: false,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final height = MediaQuery.sizeOf(ctx).height;
        return SizedBox(
          height: height * 0.88,
          child: StageCongratsSheet(
            session: session,
            progress: progress,
            stage: stage,
            medalLabel: medal,
            journeyService: journeyService,
          ),
        );
      },
    );
  }

  Future<void> _openProgressCard(BuildContext context) async {
    Navigator.of(context).pop();
    await PlayerCardSheet.open(
      context,
      session: session,
      photoBytes: session.profilePhotoBytes,
      scrollToBadges: true,
    );
  }

  Future<void> _enableShare(BuildContext context) async {
    final messenger = TopNoticeMessenger.of(context);
    try {
      await journeyService.setShareStageWinInChat(session, true);
      if (!context.mounted) return;
      messenger.showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 7),
          content: Text(
            'Sharing is on. Stage wins can appear in community chat when '
            'your profile is complete and Journey credibility is ready. '
            'Turn this off anytime under Journey → Actions.',
          ),
        ),
      );
      Navigator.of(context).pop();
    } catch (_) {
      if (!context.mounted) return;
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Finish catching up on skipped stages before you can share wins '
            'in chat.',
          ),
        ),
      );
    }
  }

  Future<void> _pinMedal(BuildContext context) async {
    final pinned = List<String>.from(session.profile.pinnedBadgeIds);
    if (pinned.contains(medalLabel)) {
      Navigator.of(context).pop();
      return;
    }
    if (pinned.length >= 3) {
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unpin a badge on your Progress Card first (max 3).'),
        ),
      );
      return;
    }
    pinned.add(medalLabel);
    session.patchProfile((cur) => cur.copyWith(pinnedBadgeIds: pinned));
    await AuthService().persistProfile(session);
    if (!context.mounted) return;
    TopNoticeMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Pinned “$medalLabel” on your Progress Card.')),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final sharingOn = progress.shareStageWinInChat;
    final alreadyPinned = session.profile.pinnedBadgeIds.contains(medalLabel);
    final canPin = !alreadyPinned && session.profile.pinnedBadgeIds.length < 3;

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
            title: 'Stage complete',
            subtitle: 'Journey medal unlocked',
            onBack: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                24,
                8,
                24,
                MediaQuery.viewInsetsOf(context).bottom + 28,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 160,
                      height: 160,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            GudGideColors.accentCream,
                            GudGideColors.tertiaryContainerLight
                                .withValues(alpha: 0.7),
                          ],
                        ),
                        border: Border.all(
                          color: GudGideColors.goldBright.withValues(alpha: 0.35),
                          width: 2,
                        ),
                      ),
                      padding: const EdgeInsets.all(28),
                      child: Image.asset(
                        'assets/icons/brand/png/3x/gg_badge_medal.png',
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) => Icon(
                          Icons.workspace_premium_rounded,
                          size: 72,
                          color: GudGideColors.goldBright,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    medalLabel,
                    textAlign: TextAlign.center,
                    style: textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Stage ${stage.number} · ${stage.title}',
                    textAlign: TextAlign.center,
                    style: textTheme.titleMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'See all your medals on your Progress Card. '
                    'Task checkpoints stay on the Journey stage list — '
                    'the shelf is for stage and lifetime medals only.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                  if (progress.hasSkippedUnverified) ...[
                    const SizedBox(height: 14),
                    Text(
                      'You jumped ahead — add how long earlier stages took so '
                      'you can share wins in chat.',
                      textAlign: TextAlign.center,
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.primary,
                        height: 1.35,
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: () => _openProgressCard(context),
                    child: const Text('See badges on Progress Card'),
                  ),
                  const SizedBox(height: 10),
                  if (!sharingOn)
                    FilledButton.tonal(
                      onPressed: () => _enableShare(context),
                      child: const Text('Share this win with the community?'),
                    )
                  else
                    OutlinedButton(
                      onPressed: null,
                      child: const Text('Shared to community (when eligible)'),
                    ),
                  const SizedBox(height: 10),
                  if (canPin)
                    TextButton(
                      onPressed: () => _pinMedal(context),
                      child: Text('Pin “$medalLabel”'),
                    )
                  else if (alreadyPinned)
                    Text(
                      'Already pinned on your Progress Card.',
                      textAlign: TextAlign.center,
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  TextButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    child: const Text('Continue'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
