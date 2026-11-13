import 'package:flutter/material.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/services/companion_router.dart';
import 'package:gudgide/services/moderation.dart';
import 'package:gudgide/services/rag_client.dart';
import 'package:gudgide/widgets/bot_avatar.dart';
import 'package:gudgide/widgets/feedback_sheet.dart';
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

  /// Header bot: last AI companion that spoke, else General (onboarding default).
  GuideCompanion get _headerCompanion {
    for (final m in widget.session.communityMessages.reversed) {
      if (m.fromAi && m.companion != null) return m.companion!;
    }
    return GuideCompanion.general;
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
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Community chat requires 100% identity confirmation. Use Discover or Profile meanwhile.',
          ),
        ),
      );
      return;
    }

    if (ModerationService.looksLikeContactExfil(text)) {
      session.warnUser('contact_exfiltration');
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

    final reply = await rag.ask(text);
    setState(() => lastReply = reply);
    session.addCommunityMessage(
      ChatLine(
        author: CompanionRouter.authorLabel(
          reply.companion,
          hitl: reply.hitl,
        ),
        text: reply.text,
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
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  headerCompanion == GuideCompanion.agency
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
        if (session.vpnLocked)
          Builder(
            builder: (context) {
              final scheme = Theme.of(context).colorScheme;
              return ColoredBox(
                color: scheme.errorContainer,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'VPN detected. Disable VPN to unlock the app.',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: scheme.onErrorContainer,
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
              );
            },
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Text(
            'Guidelines: share information carefully, do not solicit, do not exchange personal contacts. Fraud attempts are flagged to staff. Ask the Agency desk for bookings and appointments; General covers everyday guidance.',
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
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${m.author} · $flag',
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                          const SizedBox(height: 4),
                          Text(m.text),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        if (lastReply != null) _citations(lastReply!),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  onChanged: (v) => setState(() => lookingDown = v.isNotEmpty),
                  decoration: const InputDecoration(
                    hintText: 'Message the community / ask AI',
                  ),
                  onSubmitted: (_) => _send(),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                onPressed: _send,
                icon: const Icon(Icons.send),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _citations(RagReply reply) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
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
