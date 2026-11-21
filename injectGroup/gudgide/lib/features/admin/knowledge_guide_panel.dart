import 'package:flutter/material.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/services/rag_client.dart';
import 'package:gudgide/widgets/ai_message_text.dart';
import 'package:gudgide/widgets/app_action_chips.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/bot_avatar.dart';
import 'package:gudgide/widgets/chat_send_button.dart';

const kStaffOpsSurface = 'staff_ops';

class _GuideLine {
  const _GuideLine({
    required this.fromAi,
    required this.text,
    this.appActions = const [],
  });

  final bool fromAi;
  final String text;
  final List<Map<String, String>> appActions;
}

/// Staff-only AI Guide for Admin menus and procedures.
class KnowledgeGuidePanel extends StatefulWidget {
  const KnowledgeGuidePanel({
    super.key,
    required this.session,
    this.rag,
  });

  final SessionState session;
  final RagClient? rag;

  @override
  State<KnowledgeGuidePanel> createState() => _KnowledgeGuidePanelState();
}

class _KnowledgeGuidePanelState extends State<KnowledgeGuidePanel> {
  late final RagClient _rag = widget.rag ?? RagClient();
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  final List<_GuideLine> _lines = [];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final name = widget.session.profile.fullLegalName.trim();
    final greeting = name.isEmpty ? 'there' : name.split(' ').first;
    _lines.add(
      _GuideLine(
        fromAi: true,
        text:
            'Hi $greeting — ask me how to run any Admin menu. I can open Flags, '
            'Reviews, Training, Customers, and the rest with Open chips.',
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _busy) return;
    _controller.clear();
    setState(() {
      _lines.add(_GuideLine(fromAi: false, text: text));
      _busy = true;
    });
    _scrollToEnd();

    final history = <Map<String, String>>[
      for (final line in _lines.take(_lines.length - 1))
        if (line.text.isNotEmpty)
          {
            'role': line.fromAi ? 'model' : 'user',
            'text': line.text,
          },
    ];

    try {
      final reply = await _rag.ask(
        text,
        context: RagAskContext(
          surface: kStaffOpsSurface,
          history: history,
        ),
      );
      if (!mounted) return;
      setState(() {
        _lines.add(
          _GuideLine(
            fromAi: true,
            text: reply.text,
            appActions: reply.appActions,
          ),
        );
        _busy = false;
      });
      _scrollToEnd();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _lines.add(
          const _GuideLine(
            fromAi: true,
            text: 'I could not reach the Guide just now. Try again shortly.',
          ),
        );
        _busy = false;
      });
      _scrollToEnd();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final chat = GudGideChatColors.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 12),
          child: AppSectionIntro(
            title: 'Staff AI Guide',
            child: Text(
              'Quick questions and directions across every Admin menu — same '
              'chrome language as Dashboard and Training. Member chat still '
              'cannot open Admin; this surface is staff-only.',
            ),
          ),
        ),
        Expanded(
          child: AppSectionCard(
            title: 'Conversation',
            bottomPadding: 12,
            child: SizedBox(
              height: 360,
              child: ListView.builder(
                controller: _scroll,
                itemCount: _lines.length + (_busy ? 1 : 0),
                itemBuilder: (context, i) {
                  if (_busy && i == _lines.length) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          const BotAvatar(
                            shape: BotShape.square,
                            size: 28,
                            animate: false,
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: scheme.primary,
                            ),
                          ),
                        ],
                      ),
                    );
                  }
                  final line = _lines[i];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (line.fromAi) ...[
                          const BotAvatar(
                            shape: BotShape.square,
                            size: 28,
                            animate: false,
                          ),
                          const SizedBox(width: 8),
                        ],
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: line.fromAi
                                  ? chat.aiBubble
                                  : chat.userBubble,
                              borderRadius: BorderRadius.only(
                                topLeft: const Radius.circular(16),
                                topRight: const Radius.circular(16),
                                bottomLeft:
                                    Radius.circular(line.fromAi ? 4 : 16),
                                bottomRight:
                                    Radius.circular(line.fromAi ? 16 : 4),
                              ),
                              border: Border.all(
                                color: scheme.outlineVariant
                                    .withValues(alpha: 0.35),
                              ),
                            ),
                            child: line.fromAi
                                ? Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      AiMessageText(
                                        line.text,
                                        color: chat.onAiBubble,
                                      ),
                                      if (line.appActions.isNotEmpty) ...[
                                        const SizedBox(height: 8),
                                        AppActionChips(
                                          actions: line.appActions,
                                          color: chat.onAiBubble,
                                        ),
                                      ],
                                    ],
                                  )
                                : Text(
                                    line.text,
                                    style: theme.textTheme.bodyMedium
                                        ?.copyWith(color: chat.onUserBubble),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(0, 8, 0, 4),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  maxLength: 1000,
                  minLines: 1,
                  maxLines: 3,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(),
                  decoration: InputDecoration(
                    hintText: 'Ask where to review flags, topics…',
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ChatSendButton(
                busy: _busy,
                onPressed: _busy ? null : _send,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
