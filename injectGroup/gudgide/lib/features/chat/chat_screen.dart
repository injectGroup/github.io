import 'package:flutter/material.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/core/user_profile.dart';
import 'package:gudgide/features/chat/registration_flow.dart';
import 'package:gudgide/services/companion_router.dart';
import 'package:gudgide/services/moderation.dart';
import 'package:gudgide/services/rag_client.dart';
import 'package:gudgide/services/bot_sentiment.dart';
import 'package:gudgide/widgets/bot_avatar.dart';
import 'package:gudgide/widgets/bot_presence.dart';
import 'package:gudgide/widgets/feedback_sheet.dart';
import 'package:image_picker/image_picker.dart';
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
  final registration = RegistrationFlow();
  bool lookingDown = false;
  RagReply? lastReply;
  bool _busy = false;

  GuideCompanion get _headerCompanion {
    if (widget.session.needsRegistration) return GuideCompanion.general;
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
      if (widget.session.needsRegistration) {
        registration.ensureStarted(widget.session);
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = controller.text.trim();
    if (text.isEmpty || _busy) return;
    final session = widget.session;

    if (session.vpnLocked) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Disable VPN to continue')),
      );
      return;
    }

    if (session.needsRegistration) {
      setState(() => _busy = true);
      controller.clear();
      setState(() => lookingDown = false);
      BotPresence.maybeOf(context)?.setMoodFromText(text);
      await registration.handleUserText(session, text);
      if (mounted) setState(() => _busy = false);
      return;
    }

    if (!session.canJoinCommunityChat) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Complete registration and ID verification in this chat, or finish required fields in Profile.',
          ),
        ),
      );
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

    final reply = await rag.ask(text);
    if (!mounted) return;
    setState(() => lastReply = reply);
    BotPresence.maybeOf(context)?.setMoodFromText(reply.text);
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

  Future<void> _attachImage() async {
    if (!widget.session.needsRegistration) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ID image upload is part of registration.')),
      );
      return;
    }
    final step = widget.session.registrationStep;
    final needsImage = step == RegistrationChatStep.ukIdImage ||
        step == RegistrationChatStep.ngNinImage ||
        step == RegistrationChatStep.ngPassportImage;
    if (!needsImage) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Images are requested when we reach the ID photo step.'),
        ),
      );
      return;
    }

    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (picked == null || !mounted) return;
    final bytes = await picked.readAsBytes();
    setState(() => _busy = true);
    await registration.handleImage(widget.session, bytes: bytes);
    if (mounted) setState(() => _busy = false);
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
                          ? 'General guide · Registration'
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
                    'Identity ${session.identityLevel}% — confirm legal details, email code, and ID to continue. You can also edit Profile.',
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
                    ? 'General AI will collect your legal name, email, password, confirmation code, phone, address, and government ID (numbers + photo).'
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
                  final body = Text(
                    m.text,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: onBubble,
                        ),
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
                            crossAxisAlignment: CrossAxisAlignment.start,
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
                  if (verifying)
                    IconButton(
                      tooltip: 'Attach ID image',
                      onPressed: _busy ? null : _attachImage,
                      icon: const Icon(Icons.attach_file),
                    ),
                  Expanded(
                    child: TextField(
                      controller: controller,
                      enabled: !_busy,
                      onChanged: (v) =>
                          setState(() => lookingDown = v.isNotEmpty),
                      decoration: InputDecoration(
                        hintText: verifying
                            ? 'Reply to General guide…'
                            : 'Message the community / ask AI',
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _busy ? null : _send,
                    icon: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send),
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
