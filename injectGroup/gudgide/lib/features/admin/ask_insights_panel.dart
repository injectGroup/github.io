import 'dart:convert';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/admin/admin_focus.dart';
import 'package:gudgide/features/admin/knowledge_hub_chrome.dart';
import 'package:gudgide/services/rag_client.dart';
import 'package:gudgide/widgets/ai_message_text.dart';
import 'package:gudgide/widgets/app_action_chips.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/bot_avatar.dart';
import 'package:gudgide/widgets/chat_send_button.dart';
import 'package:gudgide/widgets/top_notice.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';

const kStaffInsightsSurface = 'staff_insights';

class _AskLine {
  const _AskLine({
    required this.fromAi,
    required this.text,
    this.appActions = const [],
    this.toolsUsed = const [],
    this.proposals = const [],
    this.sessionId,
    this.turnId,
  });

  final bool fromAi;
  final String text;
  final List<Map<String, String>> appActions;
  final List<String> toolsUsed;
  final List<Map<String, dynamic>> proposals;
  final String? sessionId;
  final String? turnId;
}

/// Admin Insights → Ask: grounded analyst over clusters / journey / safety.
class AskInsightsPanel extends StatefulWidget {
  const AskInsightsPanel({
    super.key,
    required this.session,
    this.rag,
    this.corridor = 'All',
    this.lifecycle = 'All',
    this.timeframe = '30d',
  });

  final SessionState session;
  final RagClient? rag;
  final String corridor;
  final String lifecycle;
  final String timeframe;

  @override
  State<AskInsightsPanel> createState() => _AskInsightsPanelState();
}

class _AskInsightsPanelState extends State<AskInsightsPanel> {
  late final RagClient _rag = widget.rag ?? RagClient();
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  final List<_AskLine> _lines = [];
  bool _busy = false;
  late final String _sessionId;

  @override
  void initState() {
    super.initState();
    final uid = (widget.session.profile.uid ?? '').trim();
    _sessionId = 'insights_${uid.isEmpty ? 'anon' : uid}';
    _lines.add(
      const _AskLine(
        fromAi: true,
        text:
            'Ask about problem clusters, journey signals, safety flags, or '
            'what to build next. I cite tools only — I never mark clusters '
            'shipped or create Yuzu tickets. North-star: 20 unique members '
            'in 30 days before Build Solution.',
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
      _lines.add(_AskLine(fromAi: false, text: text));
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
          surface: kStaffInsightsSurface,
          history: history,
          insightsFilters: {
            'corridor': widget.corridor,
            'lifecycle': widget.lifecycle,
            'timeframe': widget.timeframe,
          },
          adminAgentSessionId: _sessionId,
        ),
      );
      if (!mounted) return;
      setState(() {
        _lines.add(
          _AskLine(
            fromAi: true,
            text: reply.text,
            appActions: reply.appActions,
            toolsUsed: reply.toolsUsed,
            proposals: reply.proposals,
            sessionId: reply.adminAgentSessionId,
            turnId: reply.adminAgentTurnId,
          ),
        );
        _busy = false;
      });
      _scrollToEnd();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _lines.add(
          const _AskLine(
            fromAi: true,
            text: kGuideOfflineRecoveryCopy,
          ),
        );
        _busy = false;
      });
      _scrollToEnd();
    }
  }

  Future<void> _copyProposal(Map<String, dynamic> proposal) async {
    final pretty = const JsonEncoder.withIndent('  ').convert(proposal);
    await Clipboard.setData(ClipboardData(text: pretty));
    if (!mounted) return;
    TopNoticeMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Build-spec draft copied — paste into a Yuzu card')),
    );
  }

  Future<void> _feedback(_AskLine line, {required bool up}) async {
    final sessionId = line.sessionId ?? _sessionId;
    final turnId = line.turnId;
    if (turnId == null) {
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No turn id to rate yet')),
      );
      return;
    }
    try {
      await FirebaseFunctions.instance
          .httpsCallable('submitAdminAgentFeedback')
          .call({
        'sessionId': sessionId,
        'turnId': turnId,
        'rating': up ? 'up' : 'down',
      });
      if (!mounted) return;
      TopNoticeMessenger.of(context).showSnackBar(
        SnackBar(content: Text(up ? 'Thanks — marked useful' : 'Thanks — marked not useful')),
      );
    } catch (e) {
      if (!mounted) return;
      TopNoticeMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save feedback: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final chat = GudGideChatColors.of(context);

    return ListView(
      padding: const EdgeInsets.only(bottom: 28),
      children: [
        KnowledgeFocusCard(
          title: 'Ask Insights',
          detail:
              'Grounded analyst over Keywords, Journey, and safety signals. '
              'Filters: ${widget.corridor} · ${widget.lifecycle} · ${widget.timeframe}.',
          progress: 1,
          progressLabel: 'Cite before recommend',
          urgent: false,
        ),
        const SizedBox(height: KnowledgeHubChrome.sectionGap),
        AppSectionCard(
          title: 'Conversation',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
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
                            Text(
                              'Querying tools…',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      );
                    }
                    final line = _lines[i];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (line.fromAi && line.toolsUsed.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  for (final t in line.toolsUsed)
                                    Chip(
                                      visualDensity: VisualDensity.compact,
                                      label: Text(t),
                                      avatar: AppIcon(
                                        GudgideIcon.insights,
                                        size: 14,
                                        color: scheme.primary,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          Row(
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
                                      bottomLeft: Radius.circular(
                                        line.fromAi ? 4 : 16,
                                      ),
                                      bottomRight: Radius.circular(
                                        line.fromAi ? 16 : 4,
                                      ),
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
                                              ?.copyWith(
                                            color: chat.onUserBubble,
                                          ),
                                        ),
                                ),
                              ),
                            ],
                          ),
                          if (line.proposals.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            for (final p in line.proposals)
                              Card(
                                margin: const EdgeInsets.only(bottom: 8),
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Text(
                                        p['type']?.toString() ==
                                                'knowledge_review'
                                            ? 'Draft · Knowledge review'
                                            : 'Draft · Build-spec',
                                        style: theme.textTheme.labelLarge,
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        (p['payload'] is Map
                                                ? (p['payload']
                                                        as Map)['problem'] ??
                                                    (p['payload']
                                                        as Map)['claim'] ??
                                                    p['payload']
                                                : p)
                                            .toString(),
                                        maxLines: 4,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 8),
                                      Wrap(
                                        spacing: 8,
                                        children: [
                                          TextButton(
                                            onPressed: () => _copyProposal(
                                              Map<String, dynamic>.from(
                                                p['payload'] is Map
                                                    ? p['payload'] as Map
                                                    : p,
                                              ),
                                            ),
                                            child: const Text('Copy build-spec'),
                                          ),
                                          TextButton(
                                            onPressed: () {
                                              AdminFocus.requestDeepLink(
                                                'admin.insights.keywords',
                                              );
                                            },
                                            child: const Text('Open Keywords'),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                          if (line.fromAi && line.turnId != null)
                            Row(
                              children: [
                                IconButton(
                                  tooltip: 'Useful',
                                  onPressed: () => _feedback(line, up: true),
                                  icon: const Icon(
                                    Icons.thumb_up_outlined,
                                    size: 18,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Not useful',
                                  onPressed: () => _feedback(line, up: false),
                                  icon: const Icon(
                                    Icons.thumb_down_outlined,
                                    size: 18,
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(
                        hintText: 'e.g. Which clusters are ready to build?',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ChatSendButton(onPressed: _busy ? null : _send),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
