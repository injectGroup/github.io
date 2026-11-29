import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/ai_consent.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/services/bot_sentiment.dart';
import 'package:gudgide/services/companion_router.dart';
import 'package:gudgide/services/rag_client.dart';
import 'package:gudgide/widgets/ai_consent_gate.dart';
import 'package:gudgide/widgets/ai_message_text.dart';
import 'package:gudgide/widgets/app_action_chips.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/bot_avatar.dart';
import 'package:gudgide/widgets/chat_send_button.dart';
import 'package:gudgide/widgets/top_notice.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _kOpen = 'member_private_ai_floater_open';
const _kMinimized = 'member_private_ai_floater_minimized';
const _kDx = 'member_private_ai_floater_dx';
const _kDy = 'member_private_ai_floater_dy';

/// Draggable Private AI overlay for Discover / Journey / Workspace / Profile.
class PrivateAiFloaterController extends ChangeNotifier {
  PrivateAiFloaterController();

  bool open = false;
  bool minimized = false;
  Offset offset = const Offset(16, 100);
  bool _loaded = false;

  Future<void> load() async {
    if (_loaded) return;
    final prefs = await SharedPreferences.getInstance();
    open = prefs.getBool(_kOpen) ?? false;
    minimized = prefs.getBool(_kMinimized) ?? false;
    final dx = prefs.getDouble(_kDx);
    final dy = prefs.getDouble(_kDy);
    if (dx != null && dy != null) {
      offset = Offset(dx, dy);
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kOpen, open);
    await prefs.setBool(_kMinimized, minimized);
    await prefs.setDouble(_kDx, offset.dx);
    await prefs.setDouble(_kDy, offset.dy);
  }

  Future<void> setOpen(bool value) async {
    open = value;
    if (value) minimized = false;
    notifyListeners();
    await _persist();
  }

  Future<void> toggle() => setOpen(!open);

  Future<void> setMinimized(bool value) async {
    minimized = value;
    notifyListeners();
    await _persist();
  }

  Future<void> setOffset(Offset next, Size viewport, Size panel) async {
    final maxX = (viewport.width - panel.width).clamp(0.0, double.infinity);
    final maxY = (viewport.height - panel.height).clamp(0.0, double.infinity);
    offset = Offset(next.dx.clamp(0.0, maxX), next.dy.clamp(0.0, maxY));
    notifyListeners();
    await _persist();
  }
}

/// Compact Private AI panel — same local transcript as Lounge Private chat.
class PrivateAiFloater extends StatelessWidget {
  const PrivateAiFloater({
    super.key,
    required this.session,
    required this.controller,
    this.ragClient,
  });

  final SessionState session;
  final PrivateAiFloaterController controller;
  final RagClient? ragClient;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (!controller.open) return const SizedBox.shrink();
        final media = MediaQuery.sizeOf(context);
        final reduceMotion =
            MediaQuery.maybeOf(context)?.disableAnimations == true;
        final panelW = (media.width * 0.92).clamp(280.0, 380.0);
        final panelH = controller.minimized ? 56.0 : 380.0;
        final scheme = Theme.of(context).colorScheme;

        Widget panel = Material(
          elevation: 8,
          borderRadius: BorderRadius.circular(16),
          color: scheme.surfaceContainerHigh,
          child: SizedBox(
            width: panelW,
            height: panelH,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GestureDetector(
                  onPanUpdate: (d) {
                    controller.setOffset(
                      controller.offset + d.delta,
                      media,
                      Size(panelW, panelH),
                    );
                  },
                  child: Container(
                    height: 48,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(16),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.drag_indicator,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Private AI',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                        IconButton(
                          tooltip: controller.minimized ? 'Expand' : 'Minimize',
                          onPressed: () =>
                              controller.setMinimized(!controller.minimized),
                          icon: Icon(
                            controller.minimized
                                ? Icons.open_in_full
                                : Icons.minimize,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Close',
                          onPressed: () => controller.setOpen(false),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                  ),
                ),
                if (!controller.minimized)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                      child: _PrivateAiConversation(
                        session: session,
                        rag: ragClient ?? RagClient(),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );

        if (!reduceMotion) {
          panel = AnimatedOpacity(
            opacity: 1,
            duration: const Duration(milliseconds: 180),
            child: panel,
          );
        }

        return Positioned(
          left: controller.offset.dx.clamp(0.0, media.width - panelW),
          top: controller.offset.dy.clamp(0.0, media.height - panelH),
          child: panel,
        );
      },
    );
  }
}

/// FAB to open Private AI when the floater is closed (non-Chat tabs).
class PrivateAiFloaterFab extends StatelessWidget {
  const PrivateAiFloaterFab({
    super.key,
    required this.controller,
    required this.visible,
  });

  final PrivateAiFloaterController controller;
  final bool visible;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (!visible || controller.open) return const SizedBox.shrink();
        final bottom = MediaQuery.paddingOf(context).bottom + 88;
        return Positioned(
          right: 16,
          bottom: bottom,
          child: FloatingActionButton.extended(
            heroTag: 'private_ai_floater_fab',
            onPressed: () => controller.setOpen(true),
            icon: const AppIcon(GudgideIcon.chat, size: 20),
            label: const Text('Private AI'),
          ),
        );
      },
    );
  }
}

class _PrivateAiConversation extends StatefulWidget {
  const _PrivateAiConversation({
    required this.session,
    required this.rag,
  });

  final SessionState session;
  final RagClient rag;

  @override
  State<_PrivateAiConversation> createState() => _PrivateAiConversationState();
}

class _PrivateAiConversationState extends State<_PrivateAiConversation> {
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  bool _busy = false;

  SessionState get session => widget.session;

  @override
  void initState() {
    super.initState();
    session.addListener(_onSession);
    _ensureGreeting();
  }

  @override
  void dispose() {
    session.removeListener(_onSession);
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onSession() {
    if (mounted) setState(() {});
  }

  void _ensureGreeting() {
    if (session.communityMessages.isNotEmpty) return;
    session.addCommunityMessage(
      ChatLine(
        author: CompanionRouter.authorLabel(
          GuideCompanion.general,
          hitl: false,
        ),
        text:
            'This is your private chat with me — only you see it. '
            'Ask about your Journey, UK or Nigeria moves, or ask me to '
            'help sort Workspace → Documents. Nothing here posts to the Lounge.',
        corridor: session.corridor,
        at: DateTime.now(),
        fromAi: true,
        companion: GuideCompanion.general,
      ),
    );
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _busy) return;
    if (session.vpnLocked) {
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Disable VPN to continue')),
      );
      return;
    }

    final allowed = await ensureAiConsent(context: context, rag: widget.rag);
    if (!mounted) return;
    if (!allowed) {
      _controller.clear();
      session.addCommunityMessage(
        ChatLine(
          author: 'You',
          text: text,
          corridor: session.corridor,
          at: DateTime.now(),
        ),
      );
      session.addCommunityMessage(
        ChatLine(
          author: CompanionRouter.authorLabel(
            GuideCompanion.general,
            hitl: false,
          ),
          text: AiConsentCopy.declined,
          corridor: session.corridor,
          at: DateTime.now(),
          fromAi: true,
          companion: GuideCompanion.general,
        ),
      );
      return;
    }

    final history = session.communityMessages
        .where((m) => m.author != 'gudgide AI Security')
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

    _controller.clear();
    session.addCommunityMessage(
      ChatLine(
        author: 'You',
        text: text,
        corridor: session.corridor,
        at: DateTime.now(),
      ),
    );
    setState(() => _busy = true);
    _scrollToEnd();

    final reply = await widget.rag.ask(
      text,
      context: RagAskContext(
        surface: 'community',
        corridor: session.corridor == Corridor.nigeria ? 'NG' : 'UK',
        pathway: session.pathway?.name,
        readinessStage: session.readinessStage,
        journeyEntryStageId: session.journeyEntryStageId,
        history: history,
      ),
    );
    if (!mounted) return;

    session.addCommunityMessage(
      ChatLine(
        author: CompanionRouter.authorLabel(reply.companion, hitl: reply.hitl),
        text: reply.text,
        corridor: session.corridor,
        at: DateTime.now(),
        fromAi: true,
        companion: reply.companion,
        appActions: reply.appActions,
      ),
    );
    setState(() => _busy = false);
    _scrollToEnd();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final lines = session.communityMessages;
    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            controller: _scroll,
            padding: const EdgeInsets.only(bottom: 8),
            itemCount: lines.length + (_busy ? 1 : 0),
            itemBuilder: (context, i) {
              if (_busy && i == lines.length) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: BotAvatar(
                      shape: BotShape.square,
                      mood: BotMood.neutral,
                      size: 28,
                    ),
                  ),
                );
              }
              final m = lines[i];
              final fromAi = m.fromAi;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (fromAi) ...[
                      BotAvatar(
                        shape: m.companion == GuideCompanion.agency
                            ? BotShape.circle
                            : BotShape.square,
                        mood: BotMood.neutral,
                        size: 28,
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: fromAi
                            ? CrossAxisAlignment.start
                            : CrossAxisAlignment.end,
                        children: [
                          if (fromAi)
                            AiMessageText(
                              m.text,
                              color: Theme.of(context).colorScheme.onSurface,
                            )
                          else
                            Text(
                              m.text,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          if (fromAi && m.appActions.isNotEmpty)
                            AppActionChips(actions: m.appActions),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                minLines: 1,
                maxLines: 3,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                decoration: const InputDecoration(
                  hintText: 'Ask privately…',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 8),
            ChatSendButton(
              onPressed: _busy ? null : _send,
              busy: _busy,
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Local only · can help sort Documents',
          style: GudGideChromeText.description(context),
        ),
      ],
    );
  }
}
