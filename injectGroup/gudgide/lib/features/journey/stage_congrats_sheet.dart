import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/app_nav_scope.dart';
import 'package:gudgide/core/profile_gate_notices.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/journey/journey_end_feedback_sheet.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/features/profile/player_card_sheet.dart';
import 'package:gudgide/services/community_chat_service.dart';
import 'package:gudgide/services/journey_service.dart';
import 'package:gudgide/services/reputation_scoring.dart';
import 'package:gudgide/widgets/app_sheet_header.dart';
import 'package:gudgide/widgets/badge_unlock_celebration.dart';
import 'package:gudgide/core/inline_notice_manager.dart';
import 'package:gudgide/widgets/inline_notice.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// Milestone celebration when a Journey stage flips to completed.
///
/// Why: snackbars bury the win; stage complete is a boundary event that should
/// show the distinct 3D medal with unlock motion, deep-link to Progress Card,
/// and soft-ask for community share.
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

  void _showShareResult(
    BuildContext context,
    StageWinShareResult result, {
    required bool sharingJustEnabled,
  }) {
    final messenger = TopNoticeMessenger.of(context);
    if (result.posted && result.canOpenInChat) {
      messenger.showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 8),
          content: const Text(
            'Shared as a milestone in Journey chat.',
          ),
          action: SnackBarAction(
            label: 'View in Chat',
            onPressed: () {
              ChatFocus.pending.value = ChatMessageTarget(
                roomId: result.roomId!,
                messageId: result.messageId,
              );
              openAppNavTarget(context, 'chat.home');
            },
          ),
        ),
      );
      Navigator.of(context).pop();
      return;
    }
    final needsIdentity = !session.canJoinCommunityChat && !result.posted;
    if (needsIdentity) {
      ProfileGateNotices.show(
        context,
        session: session,
        reason: ProfileGateReason.postInChat,
      );
      return;
    }
    final message = result.posted
        ? 'Shared to that stage’s Journey chat room. Turn this off anytime under Journey → Actions.'
        : sharingJustEnabled
            ? 'Sharing is on for future wins. Finish catching up on skipped stages to post this one.'
            : 'Could not post yet. Finish catching up on skipped stages, then try again.';
    messenger.showSnackBar(
      inlineNoticeSnackBar(
        context,
        message: message,
        kind: !result.posted
            ? InlineNoticeKind.error
            : InlineNoticeKind.success,
      ),
    );
    if (result.posted) Navigator.of(context).pop();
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
      _showShareResult(context, posted, sharingJustEnabled: true);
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
    final posted =
        await journeyService.shareStageWinToLounge(session, stage);
    if (!context.mounted) return;
    _showShareResult(context, posted, sharingJustEnabled: false);
  }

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
    final stage4Open = stage.number == 3 &&
        progress.statusFor('stage-4') == JourneyStageUiStatus.active;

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
                    child: BadgeUnlockCelebration(
                      badge: medalDef,
                      size: 176,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    face.semanticLabel,
                    textAlign: TextAlign.center,
                    style: textTheme.titleMedium?.copyWith(
                      color: GudGideColors.infoBright,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Badge earned successfully!',
                    textAlign: TextAlign.center,
                    style: textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Stage ${stage.number} · ${stage.title}\n'
                    'Keep the momentum going — your Progress Card just grew.',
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
                  if (stage4Open) ...[
                    const SizedBox(height: 14),
                    Text(
                      'Stage 4 is open — start your first 90 days settle steps.',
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
                    child: const Text('See Badges of honour'),
                  ),
                  const SizedBox(height: 10),
                  if (alreadyPosted)
                    const OutlinedButton(
                      onPressed: null,
                      child: Text('Posted to Journey chat'),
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
                            ? 'Post Badge of honour to Journey chat'
                            : 'Sharing on — complete identity to post',
                      ),
                    ),
                  // Why: Stage 7 is path-end — soft-ask for product feedback via
                  // a little chat that drafts into the Feedback inbox.
                  if (stage.number == 7) ...[
                    const SizedBox(height: 10),
                    FilledButton.tonal(
                      onPressed: () => JourneyEndFeedbackSheet.open(
                        context,
                        session: session,
                        stageTitle: stage.title,
                      ),
                      child: const Text('Share feedback on your Journey?'),
                    ),
                  ],
                  TextButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    child: Text(stage4Open ? 'Open Stage 4' : 'Continue'),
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
