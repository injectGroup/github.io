import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/chat/chat_message_media.dart';
import 'package:gudgide/features/chat/chat_room_composer.dart';
import 'package:gudgide/features/chat/composer_tokens.dart';
import 'package:gudgide/services/bot_sentiment.dart';
import 'package:gudgide/services/community_chat_service.dart';
import 'package:gudgide/services/public_profile_service.dart';
import 'package:gudgide/widgets/ai_message_text.dart';
import 'package:gudgide/widgets/bot_avatar.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// Staff/admin view of a member's Private AI thread — reply like other chats.
class StaffPrivateAiScreen extends StatefulWidget {
  const StaffPrivateAiScreen({
    super.key,
    required this.memberUid,
    required this.session,
    this.corridor = 'UK',
    this.chat,
  });

  final String memberUid;
  final SessionState session;
  final String corridor;
  final CommunityChatService? chat;

  static Future<void> open(
    BuildContext context, {
    required String memberUid,
    required SessionState session,
    String corridor = 'UK',
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StaffPrivateAiScreen(
          memberUid: memberUid,
          session: session,
          corridor: corridor,
        ),
      ),
    );
  }

  @override
  State<StaffPrivateAiScreen> createState() => _StaffPrivateAiScreenState();
}

class _StaffPrivateAiScreenState extends State<StaffPrivateAiScreen> {
  late final CommunityChatService _chat =
      widget.chat ?? CommunityChatService();
  final _profiles = PublicProfileService();
  final _scroll = ScrollController();
  StreamSubscription<List<RoomMessage>>? _liveSub;
  String? _roomId;
  List<RoomMessage> _messages = const [];
  bool _loading = true;
  bool _sending = false;
  String _memberDisplayName = 'Member';

  @override
  void initState() {
    super.initState();
    unawaited(_bootstrap());
  }

  @override
  void dispose() {
    unawaited(_liveSub?.cancel());
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    try {
      final profile = await _profiles.fetch(widget.memberUid);
      if (mounted && profile != null) {
        final name = profile.displayName.trim();
        if (name.isNotEmpty) {
          _memberDisplayName = name;
        }
      }
      final roomId = await _chat.ensurePrivateAiRoom(
        ownerUid: widget.memberUid,
        corridor: widget.corridor,
      );
      if (!mounted) return;
      final page = await _chat.loadRecent(roomId);
      if (!mounted) return;
      final chrono = sortRoomMessages(page);
      final newest =
          chrono.isEmpty ? DateTime.now() : chrono.last.createdAt;
      setState(() {
        _roomId = roomId;
        _messages = chrono;
        _loading = false;
      });
      _liveSub = _chat.watchNew(roomId, since: newest).listen((fresh) {
        if (!mounted) return;
        setState(() {
          var next = List<RoomMessage>.from(_messages);
          for (final m in fresh) {
            next = mergeMessagesById(next, m);
          }
          _messages = sortRoomMessages(next);
        });
        _scrollToEnd();
      });
      _scrollToEnd();
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      TopNoticeMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open Private AI: $e')),
      );
    }
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  /// Handles from room posters plus the Private AI owner (even if silent).
  List<String> _mentionHandles() {
    final self = FirebaseAuth.instance.currentUser?.uid;
    final fromRoom = memberHandles(_messages, selfAuthorId: self);
    final ownerHandle = mentionHandle(_memberDisplayName);
    if (ownerHandle.isEmpty) return fromRoom;
    if (fromRoom.any((h) => h.toLowerCase() == ownerHandle.toLowerCase())) {
      return fromRoom;
    }
    return [ownerHandle, ...fromRoom];
  }

  Map<String, String> _mentionMap() {
    final self = FirebaseAuth.instance.currentUser?.uid ?? '';
    final map = Map<String, String>.from(
      memberHandleAuthorIds(_messages, selfAuthorId: self),
    );
    final ownerHandle = mentionHandle(_memberDisplayName).toLowerCase();
    if (ownerHandle.isNotEmpty) {
      map.putIfAbsent(ownerHandle, () => widget.memberUid);
    }
    return map;
  }

  Future<void> _send(ChatRoomComposerSend draft) async {
    final roomId = _roomId;
    if (roomId == null || _sending) return;
    final text = draft.text.trim();
    if (text.isEmpty && draft.media.isEmpty) return;
    setState(() => _sending = true);
    try {
      final room = privateAiRoomInfo(
        roomId: roomId,
        corridor: widget.corridor,
      );
      final selfUid = FirebaseAuth.instance.currentUser?.uid ?? '';
      final mentionUids = resolveMentionUids(
        text: text,
        handleToAuthorId: _mentionMap(),
        selfAuthorId: selfUid,
      );
      final sent = await _chat.sendMessage(
        roomId: roomId,
        text: text,
        session: widget.session,
        room: room,
        mentions: mentionUids,
        media: draft.media,
      );
      if (!mounted) return;
      setState(() {
        _messages = sortRoomMessages(mergeMessagesById(_messages, sent));
        _sending = false;
      });
      _scrollToEnd();
    } catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      TopNoticeMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not send: $e')),
      );
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    final self = FirebaseAuth.instance.currentUser?.uid;
    final scheme = Theme.of(context).colorScheme;
    final chatColors = GudGideChatColors.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Member Private AI'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Text(
              'Staff replies appear on the team lane. The guide does not '
              'auto-answer your messages here.\n'
              'Member: $_memberDisplayName',
              style: GudGideChromeText.description(context),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    itemCount: _messages.length,
                    itemBuilder: (context, i) {
                      final m = _messages[i];
                      final isMine = self != null && m.authorId == self;
                      final team = roomMessageIsTeamLane(
                        m,
                        isMine: isMine,
                        viewerIsStaff: true,
                      );
                      final onBubble = m.fromAi
                          ? chatColors.onBubbleFor(agency: false)
                          : team
                              ? scheme.onSecondaryContainer
                              : chatColors.onUserBubble;
                      final bubble = m.fromAi
                          ? chatColors.bubbleFor(agency: false)
                          : team
                              ? scheme.secondaryContainer
                              : chatColors.userBubble;
                      final name = m.fromAi
                          ? (m.nametag?.displayName ?? 'gudgide AI')
                          : (m.nametag?.displayName ??
                              (isMine ? 'You' : 'Staff'));
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (team) ...[
                              if (m.fromAi)
                                BotAvatar(
                                  shape: BotShape.square,
                                  size: 28,
                                  animate: false,
                                  mood: BotSentiment.fromText(m.text),
                                  trackGaze: false,
                                )
                              else
                                CircleAvatar(
                                  radius: 14,
                                  backgroundColor: scheme.primary,
                                  child: Text(
                                    name.isNotEmpty
                                        ? name[0].toUpperCase()
                                        : 'S',
                                    style: TextStyle(
                                      color: scheme.onPrimary,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              const SizedBox(width: 8),
                            ],
                            Expanded(
                              child: Column(
                                crossAxisAlignment: team
                                    ? CrossAxisAlignment.start
                                    : CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    name,
                                    style:
                                        Theme.of(context).textTheme.labelLarge,
                                  ),
                                  const SizedBox(height: 4),
                                  Align(
                                    alignment: team
                                        ? Alignment.centerLeft
                                        : Alignment.centerRight,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 12,
                                      ),
                                      decoration: BoxDecoration(
                                        color: bubble,
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          if (m.media.isNotEmpty)
                                            ChatMessageMedia(media: m.media),
                                          if (m.text.trim().isNotEmpty)
                                            m.fromAi
                                                ? AiMessageText(
                                                    m.text,
                                                    color: onBubble,
                                                  )
                                                : Text(
                                                    m.text,
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .bodyMedium
                                                        ?.copyWith(
                                                          color: onBubble,
                                                        ),
                                                  ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          SafeArea(
            top: false,
            child: ChatRoomComposer(
              roomId: _roomId,
              session: widget.session,
              busy: _sending,
              enabled: _roomId != null && !_loading,
              hintText: 'Reply as staff, @ to mention…',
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
