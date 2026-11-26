import 'package:flutter/material.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/features/profile/player_card_sheet.dart';
import 'package:gudgide/services/journey_service.dart';
import 'package:gudgide/services/reputation_scoring.dart';
import 'package:gudgide/widgets/app_sheet_header.dart';
import 'package:gudgide/widgets/honour_badge_tile.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// Milestone celebration when a Journey stage flips to completed.
///
/// Why: snackbars bury the win; stage complete is a boundary event that should
/// show the 3D medal with its number, deep-link to Progress Card, and soft-ask
/// for community share.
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
      // Why: setShare posts the latest unshared win when flipping on; still
      // call share for *this* stage in case a newer stage was already shared.
      await journeyService.setShareStageWinInChat(session, true);
      final posted =
          await journeyService.shareStageWinToLounge(session, stage);
      if (!context.mounted) return;
      messenger.showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 7),
          content: Text(
            posted
                ? 'Shared to Community Lounge. Turn this off anytime under Journey → Actions.'
                : session.canJoinCommunityChat
                    ? 'Sharing is on for future wins. Finish catching up on skipped stages to post this one.'
                    : 'Sharing is on for future wins. Finish your identity on Profile to post in Lounge.',
          ),
        ),
      );
      Navigator.of(context).pop();
    } catch (_) {
      if (!context.mounted) return;
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Finish catching up on skipped stages before you can share wins.',
          ),
        ),
      );
    }
  }

  Future<void> _retryShare(BuildContext context) async {
    final messenger = TopNoticeMessenger.of(context);
    final posted =
        await journeyService.shareStageWinToLounge(session, stage);
    if (!context.mounted) return;
    messenger.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 7),
        content: Text(
          posted
              ? 'Shared to Community Lounge.'
              : session.canJoinCommunityChat
                  ? 'Could not post yet. Finish catching up on skipped stages, then try again.'
                  : 'Finish your identity on Profile to post in Lounge.',
        ),
      ),
    );
    if (posted) Navigator.of(context).pop();
  }

  /// Why: Stage 4 stays locked until `arrivedAt`; without a congrats CTA members
  /// finish Stage 3 and think unlock is broken (Actions Mark arrived is easy to miss).
  Future<void> _markArrivedOpenStage4(BuildContext context) async {
    await journeyService.markArrived(session);
    if (!context.mounted) return;
    Navigator.of(context).pop();
  }

  bool get _needsArrivalToOpenStage4 =>
      stage.number == 3 &&
      progress.arrivedAt == null &&
      progress.statusFor('stage-4') == JourneyStageUiStatus.locked;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final sharingOn = progress.shareStageWinInChat;
    final alreadyPosted = progress.wasStageWinShared(stage.id);
    final canPostNow =
        session.canJoinCommunityChat && progress.journeyCredibilityReady;
    final face = honourBadgeFace(medalLabel);
    final medalDef = journeyBadgeDefinition(medalLabel);
    final needsArrival = _needsArrivalToOpenStage4;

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
            subtitle: 'Badge of honour unlocked',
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
                      padding: const EdgeInsets.all(12),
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
                          color:
                              GudGideColors.goldBright.withValues(alpha: 0.35),
                          width: 2,
                        ),
                      ),
                      child: HonourBadgeTile(badge: medalDef, size: 168),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    face.semanticLabel,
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
                  if (needsArrival) ...[
                    const SizedBox(height: 14),
                    Text(
                      'Stage 4 opens when you mark yourself as arrived in the UK. '
                      'Tap below when you have landed (or for a local test run).',
                      textAlign: TextAlign.center,
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.primary,
                        height: 1.35,
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  if (needsArrival) ...[
                    FilledButton(
                      onPressed: () => _markArrivedOpenStage4(context),
                      child: const Text("I've arrived — open Stage 4"),
                    ),
                    const SizedBox(height: 10),
                    FilledButton.tonal(
                      onPressed: () => _openProgressCard(context),
                      child: const Text('See Badges of honour'),
                    ),
                  ] else
                    FilledButton(
                      onPressed: () => _openProgressCard(context),
                      child: const Text('See Badges of honour'),
                    ),
                  const SizedBox(height: 10),
                  if (alreadyPosted)
                    const OutlinedButton(
                      onPressed: null,
                      child: Text('Posted to Community Lounge'),
                    )
                  else if (!sharingOn)
                    FilledButton.tonal(
                      onPressed: () => _enableShare(context),
                      child: const Text('Share this win with the community?'),
                    )
                  else
                    FilledButton.tonal(
                      onPressed:
                          canPostNow ? () => _retryShare(context) : null,
                      child: Text(
                        canPostNow
                            ? 'Post Badge of honour to Lounge'
                            : 'Sharing on — complete identity to post',
                      ),
                    ),
                  TextButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    child: Text(
                      needsArrival ? 'Not arrived yet' : 'Continue',
                    ),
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
