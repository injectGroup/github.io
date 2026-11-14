import 'package:flutter/material.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/services/companion_router.dart';
import 'package:gudgide/services/moderation.dart';
import 'package:gudgide/services/rag_client.dart';
import 'package:gudgide/services/bot_sentiment.dart';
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
  bool lookingDown = false;
  RagReply? lastReply;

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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _maybeNudgeToProfile();
    });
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
    controller.dispose();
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

    // Why: mentorship / premium offers need Journey credibility (Trailblazer or
    // no open Skipped stages) so veterans backfill before coaching others.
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

    BotPresence.maybeOf(context)?.setMoodFromText(text);
    session.addCommunityMessage(
      ChatLine(
        author: 'You',
        text: text,
        corridor: session.corridor,
        at: DateTime.now(),
      ),
    );
    controller.clear();
    setState(() => lookingDown = false);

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

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final headerCompanion = _headerCompanion;
    final verifying = session.needsRegistration;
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
                          : headerCompanion == GuideCompanion.agency
                              ? 'Community chat · Agency desk'
                              : 'Community chat · General guide',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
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
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(
                verifying
                    ? 'Personal registration stays on Profile — never collected in this community space.'
                    : 'Guidelines: share information carefully, do not solicit, do not exchange personal contacts. Ask the Agency desk for bookings; General covers everyday guidance.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: session.communityMessages.length,
                itemBuilder: (context, i) {
                  final m = session.communityMessages[i];
                  final flag = m.corridor == Corridor.nigeria ? 'NG' : 'UK';
                  // Why: bubble hue matches avatar (gold General / blue Agency);
                  // customer stays white + black text.
                  final chat = GudGideChatColors.of(context);
                  final scheme = Theme.of(context).colorScheme;
                  final agency = m.companion == GuideCompanion.agency;
                  final bubbleColor = m.fromAi
                      ? chat.bubbleFor(agency: agency)
                      : chat.userBubble;
                  final onBubble = m.fromAi
                      ? chat.onBubbleFor(agency: agency)
                      : chat.onUserBubble;
                  final isAi = m.fromAi;
                  // Why: AI replies may include light markdown; themed renderer
                  // keeps Gemini-clean typography. User messages stay plain.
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
                            crossAxisAlignment: isAi
                                ? CrossAxisAlignment.start
                                : CrossAxisAlignment.end,
                            children: [
                              Text(
                                '${m.author} · $flag',
                                style: Theme.of(context).textTheme.labelLarge,
                              ),
                              const SizedBox(height: 4),
                              Align(
                                alignment: isAi
                                    ? Alignment.centerLeft
                                    : Alignment.centerRight,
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
                                      bottomLeft:
                                          Radius.circular(isAi ? 6 : 18),
                                      bottomRight:
                                          Radius.circular(isAi ? 18 : 6),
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
                              if (m.localImageBytes != null) ...[
                                const SizedBox(height: 8),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.memory(
                                    m.localImageBytes!,
                                    height: 120,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ],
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
              ),
            ),
            if (lastReply != null && !verifying) _citations(lastReply!),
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
                            : 'Message the community / ask AI',
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    // Why: filled uses primary gold — black fails contrast in
                    // light mode; onPrimary is cream/white on that fill.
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
          if (reply.checklist.isNotEmpty) ...[
            Text('Checklist', style: Theme.of(context).textTheme.labelLarge),
            ...reply.checklist.map((s) => Text('· $s')),
          ],
        ],
      ),
    );
  }
}
