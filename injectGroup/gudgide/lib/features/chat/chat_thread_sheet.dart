import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/chat/chat_message_media.dart';
import 'package:gudgide/features/chat/chat_room_composer.dart';
import 'package:gudgide/features/chat/composer_tokens.dart';
import 'package:gudgide/features/workspace/workspace_tall_sheet.dart';
import 'package:gudgide/services/community_chat_service.dart';
import 'package:gudgide/widgets/ai_message_text.dart';
import 'package:gudgide/widgets/app_sheet_header.dart';
import 'package:gudgide/widgets/bot_avatar.dart';
import 'package:gudgide/widgets/profile_photo_avatar.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// One-level thread sheet for a room message root (milestone or question).
///
/// Sticky root at top, live replies with [threadRootId], pinned composer.
Future<void> openChatThreadSheet({
  required BuildContext context,
  required SessionState session,
  required CommunityChatService chat,
  required String roomId,
  required RoomMessage root,
}) {
  return showWorkspaceTallSheet<void>(
    context: context,
    builder: (ctx) => ChatThreadSheet(
      session: session,
      chat: chat,
      roomId: roomId,
      root: root,
    ),
  );
}

class ChatThreadSheet extends StatefulWidget {
  const ChatThreadSheet({
    super.key,
    required this.session,
    required this.chat,
    required this.roomId,
    required this.root,
  });

  final SessionState session;
  final CommunityChatService chat;
  final String roomId;
  final RoomMessage root;

  @override
  State<ChatThreadSheet> createState() => _ChatThreadSheetState();
}

class _ChatThreadSheetState extends State<ChatThreadSheet> {
  StreamSubscription<List<RoomMessage>>? _sub;
  List<RoomMessage> _replies = const [];
  var _sending = false;
  var _localReplyCount = 0;

  @override
  void initState() {
    super.initState();
    _localReplyCount = widget.root.replyCount;
    _sub = widget.chat
        .watchThreadReplies(widget.roomId, widget.root.id)
        .listen((list) {
      if (!mounted) return;
      setState(() {
        _replies = list;
        if (list.length > _localReplyCount) {
          _localReplyCount = list.length;
        }
      });
    });
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel() ?? Future<void>.value());
    super.dispose();
  }

  List<String> _mentionHandles() {
    final self = widget.session.profile.uid ?? '';
    final pool = <RoomMessage>[widget.root, ..._replies];
    return memberHandles(pool, selfAuthorId: self);
  }

  Map<String, String> _mentionMap() {
    final self = widget.session.profile.uid ?? '';
    final pool = <RoomMessage>[widget.root, ..._replies];
    return memberHandleAuthorIds(pool, selfAuthorId: self);
  }

  Future<void> _send(ChatRoomComposerSend draft) async {
    final text = draft.text.trim();
    if ((text.isEmpty && draft.media.isEmpty) || _sending) return;
    setState(() => _sending = true);
    final messenger = TopNoticeMessenger.of(context);
    try {
      final mentionUids = resolveMentionUids(
        text: text,
        handleToAuthorId: _mentionMap(),
        selfAuthorId: widget.session.profile.uid ?? '',
      );
      await widget.chat.sendMessage(
        roomId: widget.roomId,
        text: text,
        session: widget.session,
        replyTo: ReplyRef.fromMessage(widget.root),
        threadRootId: widget.root.id,
        mentions: mentionUids,
        media: draft.media,
      );
      if (mounted) {
        setState(() => _localReplyCount += 1);
      }
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Could not send reply: $e')),
      );
      rethrow;
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Why: prefer session uid so widget tests do not need Firebase.initializeApp.
    final uid = widget.session.profile.uid;
    final title = widget.root.isMilestone ? 'Milestone thread' : 'Thread';

    return Material(
      color: scheme.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSheetHeader(
            title: title,
            subtitle: _localReplyCount == 0
                ? 'Be the first to reply'
                : '$_localReplyCount ${_localReplyCount == 1 ? 'reply' : 'replies'}',
            onBack: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              children: [
                _ThreadBubble(
                  message: widget.root,
                  isMine: widget.root.authorId == uid,
                  emphasizeMilestone: widget.root.isMilestone,
                ),
                const SizedBox(height: 12),
                Text(
                  'Replies',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                if (_replies.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'No replies yet — congratulate or ask a follow-up.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  )
                else
                  ..._replies.map(
                    (m) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _ThreadBubble(
                        message: m,
                        isMine: m.authorId == uid,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: ChatRoomComposer(
              roomId: widget.roomId,
              session: widget.session,
              busy: _sending,
              hintText: 'Reply in thread, @ to tag…',
              enableMentions: true,
              enableTopics: false,
              enableMedia: true,
              memberHandles: _mentionHandles(),
              onSend: _send,
            ),
          ),
        ],
      ),
    );
  }
}

class _ThreadBubble extends StatelessWidget {
  const _ThreadBubble({
    required this.message,
    required this.isMine,
    this.emphasizeMilestone = false,
  });

  final RoomMessage message;
  final bool isMine;
  final bool emphasizeMilestone;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final chatColors = GudGideChatColors.of(context);
    final tag = message.nametag;
    final isAi = message.fromAi || message.isSystem;
    final name = tag?.displayName ?? (isAi ? 'gudgide AI' : 'Member');
    final bubbleColor = isAi
        ? chatColors.aiBubble
        : isMine
        ? chatColors.userBubble
        : scheme.surfaceContainerLowest;
    final onBubble = isAi
        ? chatColors.onAiBubble
        : isMine
        ? chatColors.onUserBubble
        : scheme.onSurface;

    // Why: white customer bubbles keep black body copy via onBubble, but name
    // / meta used ambient dark cream — wrap light fills so Theme onSurface
    // re-pairs for the whole bubble (nav/thread chrome stays readable).
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: bubbleColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: emphasizeMilestone
              ? GudGideColors.goldBright.withValues(alpha: 0.55)
              : scheme.outlineVariant.withValues(alpha: 0.45),
          width: emphasizeMilestone ? 1.5 : 1,
        ),
      ),
      child: GudGideTheme.surfaceAware(
        context: context,
        fill: bubbleColor,
        child: Builder(
          builder: (bubbleContext) {
            final bubbleScheme = Theme.of(bubbleContext).colorScheme;
            final nameColor = isAi ? onBubble : bubbleScheme.onSurface;
            final metaColor = isAi
                ? onBubble.withValues(alpha: 0.75)
                : bubbleScheme.onSurfaceVariant;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (isAi)
                      const BotAvatar(
                        shape: BotShape.circle,
                        size: 28,
                        animate: false,
                        trackGaze: false,
                      )
                    else
                      ProfilePhotoAvatar(
                        photoUrl: tag?.photoUrl ?? '',
                        radius: 14,
                      ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: name,
                              style: Theme.of(bubbleContext)
                                  .textTheme
                                  .labelLarge
                                  ?.copyWith(color: nameColor),
                            ),
                            if (message.isMilestone)
                              TextSpan(
                                text: ' · Milestone',
                                style: Theme.of(bubbleContext)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(
                                      color: GudGideTheme.brandAccentOf(
                                        bubbleContext,
                                      ),
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (message.replyTo != null && !emphasizeMilestone) ...[
                  Text(
                    'Replying to ${message.replyTo!.authorName}',
                    style: Theme.of(bubbleContext).textTheme.labelSmall?.copyWith(
                          color: metaColor,
                        ),
                  ),
                  const SizedBox(height: 4),
                ],
                if (message.media.isNotEmpty) ...[
                  ChatMessageMedia(media: message.media),
                  if (message.text.trim().isNotEmpty) const SizedBox(height: 8),
                ],
                if (message.text.trim().isNotEmpty)
                  if (isAi)
                    AiMessageText(message.text, color: onBubble)
                  else
                    Text(
                      message.text,
                      style: TextStyle(color: onBubble, height: 1.35),
                    ),
              ],
            );
          },
        ),
      ),
    );
  }
}
