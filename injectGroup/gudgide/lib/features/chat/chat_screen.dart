import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/profile/player_card_sheet.dart';
import 'package:gudgide/services/companion_router.dart';
import 'package:gudgide/services/community_chat_service.dart';
import 'package:gudgide/services/moderation.dart';
import 'package:gudgide/services/rag_client.dart';
import 'package:gudgide/services/bot_sentiment.dart';
import 'package:gudgide/services/reputation_scoring.dart';
import 'package:gudgide/widgets/ai_message_text.dart';
import 'package:gudgide/widgets/bot_avatar.dart';
import 'package:gudgide/widgets/bot_presence.dart';
import 'package:gudgide/widgets/feedback_screen.dart';
import 'package:gudgide/widgets/profile_photo_avatar.dart';
import 'package:url_launcher/url_launcher.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.session});

  final SessionState session;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final controller = TextEditingController();
  final rag = RagClient();
  final chat = CommunityChatService();
  final scrollController = ScrollController();

  bool lookingDown = false;
  bool askAi = false;
  bool loadingRoom = false;
  RagReply? lastReply;
  String? roomId;
  List<RoomMessage> roomMessages = [];
  StreamSubscription<List<RoomMessage>>? _liveSub;

  static const _profileNudgeText =
      'To join community chat, complete your registration on Profile — '
      'add your phone, address, and ID documents there. '
      'We keep personal details off this community space.';

  GuideCompanion get _headerCompanion {
    for (final m in widget.session.communityMessages.reversed) {
      if (m.fromAi && m.companion != null) return m.companion!;
    }
    return widget.session.profile.preferredCompanion;
  }

  bool get _useRooms =>
      widget.session.canJoinCommunityChat &&
      FirebaseAuth.instance.currentUser != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _maybeNudgeToProfile();
      _bootstrapRoom();
    });
    scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!scrollController.hasClients || loadingRoom || roomId == null) return;
    if (scrollController.position.pixels >=
        scrollController.position.maxScrollExtent - 80) {
      _loadOlder();
    }
  }

  Future<void> _bootstrapRoom() async {
    if (!_useRooms) return;
    setState(() => loadingRoom = true);
    try {
      await chat.ensureRooms();
      final id = chat.defaultRoomIdFor(widget.session.corridor);
      await _switchRoom(id);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Chat room unavailable: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => loadingRoom = false);
    }
  }

  Future<void> _switchRoom(String id) async {
    await _liveSub?.cancel();
    setState(() {
      roomId = id;
      roomMessages = chat.cachedPage(id) ?? [];
      loadingRoom = true;
    });
    final page = await chat.loadRecent(id);
    if (!mounted) return;
    // Newest-first from query → chronological for UI
    final chrono = sortRoomMessages(page);
    final newest = chrono.isEmpty ? DateTime.now() : chrono.last.createdAt;
    setState(() {
      roomMessages = chrono;
      loadingRoom = false;
    });
    _liveSub = chat.watchNew(id, since: newest).listen((fresh) {
      if (!mounted) return;
      setState(() {
        final byId = {for (final m in roomMessages) m.id: m};
        for (final m in fresh) {
          byId[m.id] = m;
        }
        roomMessages = sortRoomMessages(byId.values.toList());
      });
    });
  }

  Future<void> _loadOlder() async {
    final id = roomId;
    if (id == null || roomMessages.isEmpty) return;
    setState(() => loadingRoom = true);
    try {
      final oldest = roomMessages.first;
      final all = await chat.loadOlder(id, before: oldest);
      if (!mounted) return;
      setState(() => roomMessages = sortRoomMessages(all));
    } finally {
      if (mounted) setState(() => loadingRoom = false);
    }
  }

  void _maybeNudgeToProfile() {
    final session = widget.session;
    if (!session.needsRegistration || session.profileRegistrationNudgeShown) {
      return;
    }
    session.markProfileRegistrationNudgeShown();
    session.addCommunityMessage(
      ChatLine(
        author: CompanionRouter.authorLabel(
          GuideCompanion.general,
          hitl: false,
        ),
        text: _profileNudgeText,
        corridor: session.corridor,
        at: DateTime.now(),
        fromAi: true,
        companion: GuideCompanion.general,
      ),
    );
  }

  @override
  void dispose() {
    _liveSub?.cancel();
    controller.dispose();
    scrollController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = controller.text.trim();
    if (text.isEmpty) return;
    final session = widget.session;

    if (session.vpnLocked) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Disable VPN to continue')),
      );
      return;
    }

    if (!session.canJoinCommunityChat) {
      _maybeNudgeToProfile();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Complete your registration on Profile to continue in community chat.',
          ),
        ),
      );
      controller.clear();
      setState(() => lookingDown = false);
      return;
    }

    if (ModerationService.looksLikeContactExfil(text)) {
      session.warnUser('contact_exfiltration');
      const securityText =
          'Sharing contact details or moving conversations off-platform is not allowed. Warning applied.';
      BotPresence.maybeOf(context)?.setMoodFromText(securityText);
      if (_useRooms && roomId != null && !askAi) {
        // Still block post — local notice only
      }
      session.addCommunityMessage(
        ChatLine(
          author: 'gudgide AI Security',
          text:
              'Sharing contact details or moving conversations off-platform is not allowed. Warning ${session.banStrikes}/2.',
          corridor: session.corridor,
          at: DateTime.now(),
          fromAi: true,
        ),
      );
      controller.clear();
      setState(() {});
      return;
    }

    if (ModerationService.looksLikeMentorshipOffer(text) &&
        !session.canOfferMentorship) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Mentorship and premium offers unlock after you backfill skipped '
            'Journey stages (or earn Trailblazer) and finish identity.',
          ),
        ),
      );
      return;
    }

    // Sovereign: paid mentorship language allowed when credibility ready.
    BotPresence.maybeOf(context)?.setMoodFromText(text);
    controller.clear();
    setState(() => lookingDown = false);

    if (_useRooms && roomId != null && !askAi) {
      try {
        ChatRoomInfo? room;
        for (final r in kDefaultChatRooms) {
          if (r.id == roomId) {
            room = r;
            break;
          }
        }
        final sent = await chat.sendMessage(
          roomId: roomId!,
          text: text,
          session: session,
          room: room,
          priority: session.profile.reputation.tier != ReputationTier.member,
        );
        if (!mounted) return;
        setState(() {
          final byId = {for (final m in roomMessages) m.id: m};
          byId[sent.id] = sent;
          roomMessages = sortRoomMessages(byId.values.toList());
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !scrollController.hasClients) return;
          scrollController.jumpTo(scrollController.position.maxScrollExtent);
        });
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not send: $e')),
          );
        }
      }
      return;
    }

    // Ask AI path (or pre-room fallback)
    session.addCommunityMessage(
      ChatLine(
        author: 'You',
        text: text,
        corridor: session.corridor,
        at: DateTime.now(),
      ),
    );

    final history = session.communityMessages
        .where((m) => m.text.trim().isNotEmpty)
        .toList()
        .reversed
        .take(6)
        .toList()
        .reversed
        .map(
          (m) => <String, String>{
            'role': m.fromAi ? 'model' : 'user',
            'text': m.text,
          },
        )
        .toList();

    final reply = await rag.ask(
      text,
      context: RagAskContext(
        surface: 'community',
        corridor: session.corridor == Corridor.nigeria ? 'NG' : 'UK',
        pathway: session.pathway?.name,
        history: history,
      ),
    );
    if (!mounted) return;
    setState(() => lastReply = reply);
    BotPresence.maybeOf(context)?.setMoodFromText(reply.text);
    session.addCommunityMessage(
      ChatLine(
        author: CompanionRouter.authorLabel(
          reply.companion,
          hitl: reply.hitl,
        ),
        text: reply.hitl && reply.escalationId != null
            ? '${reply.text}\n\nSupport ticket: ${reply.escalationId}'
            : reply.text,
        corridor: session.corridor,
        at: DateTime.now(),
        fromAi: true,
        companion: reply.companion,
      ),
    );
  }

  Future<void> _react(RoomMessage m, String type) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || m.authorId == uid || roomId == null) return;
    try {
      await chat.react(roomId: roomId!, messageId: m.id, type: type);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              type == 'verified' ? 'Marked Verified (+1 rep)' : 'Marked Helpful (+1 rep)',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final headerCompanion = _headerCompanion;
    final verifying = session.needsRegistration;
    final rooms = chat.roomsFor(session.corridor);

    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
              child: Row(
                children: [
                  BotAvatar(
                    shape: CompanionRouter.shapeFor(headerCompanion),
                    size: 40,
                    lookingDown: lookingDown,
                    animate: true,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      verifying
                          ? 'Community chat · Registration needed'
                          : askAi
                              ? 'Ask AI · Guide desk'
                              : 'Community rooms',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  if (_useRooms)
                    IconButton(
                      tooltip: askAi ? 'Switch to room chat' : 'Ask AI',
                      onPressed: () => setState(() => askAi = !askAi),
                      icon: Icon(
                        askAi ? Icons.forum_outlined : Icons.smart_toy_outlined,
                      ),
                    ),
                  if (session.profile.reputation.tier == ReputationTier.gold ||
                      session.profile.reputation.tier ==
                          ReputationTier.sovereign)
                    IconButton(
                      tooltip: 'Ping HITL (Gold+)',
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        try {
                          await chat.requestHitlPing(
                            reason: 'contributor_hitl',
                            snippet: 'Gold Guide requested human support',
                          );
                          messenger.showSnackBar(
                            const SnackBar(
                              content: Text('HITL ticket opened'),
                            ),
                          );
                        } catch (e) {
                          messenger.showSnackBar(
                            SnackBar(content: Text('$e')),
                          );
                        }
                      },
                      icon: const Icon(Icons.support_agent),
                    ),
                  IconButton(
                    tooltip: 'Feedback',
                    onPressed: () => showMenuFeedback(context, session, 'Chat'),
                    icon: const Icon(Icons.rate_review_outlined),
                  ),
                ],
              ),
            ),
            if (verifying)
              Material(
                color: Theme.of(context).colorScheme.secondaryContainer,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Text(
                    'Identity ${session.identityLevel}% — open Profile to finish phone, address, and ID verification.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context)
                              .colorScheme
                              .onSecondaryContainer,
                        ),
                  ),
                ),
              ),
            if (session.vpnLocked)
              ColoredBox(
                color: Theme.of(context).colorScheme.errorContainer,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'VPN detected. Disable VPN to unlock the app.',
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onErrorContainer,
                              ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => session.setVpnLocked(false),
                        child: const Text('I disabled VPN'),
                      ),
                    ],
                  ),
                ),
              ),
            if (_useRooms && !askAi)
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    for (final r in rooms)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(r.title),
                          selected: roomId == r.id,
                          onSelected: (_) => _switchRoom(r.id),
                        ),
                      ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(
                verifying
                    ? 'Personal registration stays on Profile — never collected in this community space.'
                    : askAi
                        ? 'AI answers use verified knowledge first; live search only when facts are missing or expired.'
                        : 'Guidelines: share carefully, no contact exchange. Tap Helpful / Verified to grow community trust — never penalties for honest mistakes.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            Expanded(
              child: _useRooms && !askAi
                  ? _roomList(context)
                  : _aiTranscriptList(context),
            ),
            if (lastReply != null && askAi && !verifying) _citations(lastReply!),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: controller,
                      onChanged: (v) =>
                          setState(() => lookingDown = v.isNotEmpty),
                      decoration: InputDecoration(
                        hintText: verifying
                            ? 'Complete Profile to unlock community…'
                            : askAi
                                ? 'Ask the AI guide…'
                                : 'Message the community…',
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    style: IconButton.styleFrom(
                      foregroundColor:
                          Theme.of(context).colorScheme.onPrimary,
                    ),
                    onPressed: _send,
                    icon: const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _roomList(BuildContext context) {
    if (loadingRoom && roomMessages.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (roomMessages.isEmpty) {
      return Center(
        child: Text(
          'No messages yet — be the first to help someone in this room.',
          style: Theme.of(context).textTheme.bodyMedium,
          textAlign: TextAlign.center,
        ),
      );
    }
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return ListView.builder(
      controller: scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: roomMessages.length,
      itemBuilder: (context, i) {
        final m = roomMessages[i];
        return _RoomBubble(
          message: m,
          isMine: m.authorId == uid,
          onReactHelpful: () => _react(m, 'helpful'),
          onReactVerified: () => _react(m, 'verified'),
          onOpenCard: m.fromAi || m.isSystem
              ? null
              : () => PlayerCardSheet.open(context, session: widget.session),
        );
      },
    );
  }

  Widget _aiTranscriptList(BuildContext context) {
    final session = widget.session;
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: session.communityMessages.length,
      itemBuilder: (context, i) {
        final m = session.communityMessages[i];
        final flag = m.corridor == Corridor.nigeria ? 'NG' : 'UK';
        final chatColors = GudGideChatColors.of(context);
        final scheme = Theme.of(context).colorScheme;
        final agency = m.companion == GuideCompanion.agency;
        final bubbleColor = m.fromAi
            ? chatColors.bubbleFor(agency: agency)
            : chatColors.userBubble;
        final onBubble = m.fromAi
            ? chatColors.onBubbleFor(agency: agency)
            : chatColors.onUserBubble;
        final isAi = m.fromAi;
        final body = isAi
            ? AiMessageText(m.text, color: onBubble)
            : Text(
                m.text,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: onBubble),
              );
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (m.fromAi && m.companion != null) ...[
                BotAvatar(
                  shape: CompanionRouter.shapeFor(m.companion!),
                  size: 28,
                  animate: false,
                  mood: BotSentiment.fromText(m.text),
                  trackGaze: false,
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment:
                      isAi ? CrossAxisAlignment.start : CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${m.author} · $flag',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 4),
                    Align(
                      alignment:
                          isAi ? Alignment.centerLeft : Alignment.centerRight,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: bubbleColor,
                          borderRadius: BorderRadius.only(
                            topLeft: const Radius.circular(18),
                            topRight: const Radius.circular(18),
                            bottomLeft: Radius.circular(isAi ? 6 : 18),
                            bottomRight: Radius.circular(isAi ? 18 : 6),
                          ),
                          border: Border.all(
                            color: scheme.outline.withValues(
                              alpha: isAi ? 0.2 : 0.12,
                            ),
                          ),
                        ),
                        child: body,
                      ),
                    ),
                  ],
                ),
              ),
              if (!m.fromAi) ...[
                const SizedBox(width: 8),
                ProfilePhotoAvatar(
                  photoUrl: session.profile.profilePhotoUrl,
                  photoBytes: session.profilePhotoBytes,
                  radius: 14,
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _citations(RagReply reply) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (reply.hitl) ...[
            Material(
              color: Theme.of(context).colorScheme.tertiaryContainer,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Text(
                  reply.escalationId == null
                      ? 'Human support requested — a adviser will follow up.'
                      : 'Human support ticket ${reply.escalationId} is open.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context)
                            .colorScheme
                            .onTertiaryContainer,
                      ),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
          if (reply.offline)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'Showing offline guidance — reconnect for live Vertex answers.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          Text('Sources', style: Theme.of(context).textTheme.labelLarge),
          ...reply.citations.map(
            (c) => TextButton(
              onPressed: () => launchUrl(Uri.parse(c['url']!)),
              child: Text(c['title']!),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoomBubble extends StatelessWidget {
  const _RoomBubble({
    required this.message,
    required this.isMine,
    required this.onReactHelpful,
    required this.onReactVerified,
    this.onOpenCard,
  });

  final RoomMessage message;
  final bool isMine;
  final VoidCallback onReactHelpful;
  final VoidCallback onReactVerified;
  final VoidCallback? onOpenCard;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tag = message.nametag;
    final name = tag?.displayName ?? (message.fromAi ? 'gudgide AI' : 'Member');
    final meta = tag == null
        ? (message.fromAi ? 'AI' : '')
        : '${tag.guideLabel}'
            '${tag.topBadge != null ? ' · ${tag.topBadge}' : ''}'
            ' · Trust ${tag.trustScore.toStringAsFixed(0)}%';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: onOpenCard,
            customBorder: const CircleBorder(),
            child: ProfilePhotoAvatar(
              photoUrl: tag?.photoUrl ?? '',
              radius: 16,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: name,
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      if (meta.isNotEmpty)
                        TextSpan(
                          text: ' · $meta',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                        ),
                      if (message.priority)
                        TextSpan(
                          text: ' · priority',
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                color: GudGideColors.goldBright,
                              ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: message.fromAi || message.isSystem
                        ? scheme.secondaryContainer.withValues(alpha: 0.55)
                        : scheme.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: scheme.outlineVariant.withValues(alpha: 0.45),
                    ),
                  ),
                  child: message.fromAi || message.isSystem
                      ? AiMessageText(
                          message.text,
                          color: scheme.onSecondaryContainer,
                        )
                      : Text(message.text),
                ),
                if (message.aiNote != null && message.aiNote!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    message.aiNote!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.primary,
                          fontStyle: FontStyle.italic,
                        ),
                  ),
                ],
                if (!message.fromAi && !message.isSystem && !isMine) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      TextButton.icon(
                        onPressed: onReactHelpful,
                        icon: const Icon(Icons.thumb_up_alt_outlined, size: 16),
                        label: Text('Helpful ${message.helpfulCount}'),
                      ),
                      TextButton.icon(
                        onPressed: onReactVerified,
                        icon: const Icon(Icons.verified_outlined, size: 16),
                        label: Text('Verified ${message.verifiedCount}'),
                      ),
                    ],
                  ),
                ] else if (!message.fromAi &&
                    (message.helpfulCount > 0 || message.verifiedCount > 0)) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Helpful ${message.helpfulCount} · Verified ${message.verifiedCount}',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
