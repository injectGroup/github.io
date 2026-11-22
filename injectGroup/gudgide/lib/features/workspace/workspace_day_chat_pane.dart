import 'dart:async';

import 'package:gudgide/widgets/validated_text_field.dart';
import 'package:flutter/material.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/chat/ai_reply_report_sheet.dart';
import 'package:gudgide/features/workspace/workspace_action_card.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';
import 'package:gudgide/core/ai_consent.dart';
import 'package:gudgide/services/composer_draft_store.dart';
import 'package:gudgide/services/member_report_service.dart';
import 'package:gudgide/services/rag_client.dart';
import 'package:gudgide/widgets/ai_consent_gate.dart';
import 'package:gudgide/widgets/ai_message_text.dart';
import 'package:gudgide/widgets/app_action_chips.dart';
import 'package:gudgide/widgets/bot_avatar.dart';
import 'package:gudgide/widgets/chat_send_button.dart';
import 'package:gudgide/widgets/top_notice.dart';

class _DayChatLine {
  const _DayChatLine({
    required this.fromAi,
    required this.text,
    this.appActions = const [],
  });

  final bool fromAi;
  final String text;
  final List<Map<String, String>> appActions;
}

/// Compact day-scoped Workspace AI conversation under the calendar chrome.
class WorkspaceDayChatPane extends StatefulWidget {
  const WorkspaceDayChatPane({
    super.key,
    required this.session,
    required this.selectedDay,
    required this.dayEvents,
  });

  final SessionState session;
  final DateTime selectedDay;
  final List<WorkspaceCalendarEvent> dayEvents;

  @override
  State<WorkspaceDayChatPane> createState() => _WorkspaceDayChatPaneState();
}

class _WorkspaceDayChatPaneState extends State<WorkspaceDayChatPane>
    with WidgetsBindingObserver {
  final _rag = RagClient();
  final _memberReports = MemberReportService();
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  final Map<String, List<_DayChatLine>> _byDay = {};
  List<WorkspaceAiAction> _actions = const [];
  bool _busy = false;
  Timer? _draftTimer;
  bool _draftReady = false;

  String get _dayKey {
    final d = widget.selectedDay;
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  String get _draftKey => ComposerDraftStore.keyWorkspaceDay(_dayKey);

  List<_DayChatLine> get _lines => _byDay.putIfAbsent(_dayKey, () {
        final name = widget.session.profile.fullLegalName.trim();
        final greeting = name.isEmpty ? 'there' : name.split(' ').first;
        return [
          _DayChatLine(
            fromAi: true,
            text: "Hey $greeting — what's on your mind for "
                '${_prettyDay(widget.selectedDay)}?',
          ),
        ];
      });

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller.addListener(_onDraftChanged);
    unawaited(_restoreDraft());
  }

  @override
  void didUpdateWidget(covariant WorkspaceDayChatPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_sameDay(oldWidget.selectedDay, widget.selectedDay)) {
      unawaited(_flushDraftForDay(oldWidget.selectedDay));
      _draftReady = false;
      _draftTimer?.cancel();
      _controller.clear();
      setState(() => _actions = const []);
      unawaited(_restoreDraft());
    }
  }

  @override
  void dispose() {
    final draftSnap = _controller.text;
    final draftKey = _draftKey;
    final ready = _draftReady;
    _draftTimer?.cancel();
    if (ready) {
      unawaited(ComposerDraftStore.save(draftKey, draftSnap));
    }
    WidgetsBinding.instance.removeObserver(this);
    _controller.removeListener(_onDraftChanged);
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      unawaited(_flushDraft());
    }
  }

  void _onDraftChanged() {
    if (!_draftReady) return;
    _draftTimer?.cancel();
    _draftTimer = Timer(const Duration(milliseconds: 400), () {
      if (!mounted || !_draftReady) return;
      unawaited(ComposerDraftStore.save(_draftKey, _controller.text));
    });
  }

  Future<void> _restoreDraft() async {
    _draftReady = false;
    _draftTimer?.cancel();
    final draft = await ComposerDraftStore.load(_draftKey);
    if (!mounted) return;
    if (draft.isNotEmpty && _controller.text.isEmpty) {
      _controller.value = TextEditingValue(
        text: draft,
        selection: TextSelection.collapsed(offset: draft.length),
      );
    }
    _draftReady = true;
  }

  Future<void> _flushDraft() async {
    _draftTimer?.cancel();
    if (!_draftReady) return;
    await ComposerDraftStore.save(_draftKey, _controller.text);
  }

  Future<void> _flushDraftForDay(DateTime day) async {
    _draftTimer?.cancel();
    final key = ComposerDraftStore.keyWorkspaceDay(
      '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}',
    );
    await ComposerDraftStore.save(key, _controller.text);
  }

  Future<void> _openAiReport(String replyText) async {
    final sent = await AiReplyReportSheet.open(
      context,
      replyText: replyText,
      reports: _memberReports,
    );
    if (!mounted || sent != true) return;
    TopNoticeMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Thank you. The team will review this report.'),
      ),
    );
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _busy) return;
    final allowed = await ensureAiConsent(context: context, rag: _rag);
    if (!mounted) return;
    if (!allowed) {
      _controller.clear();
      unawaited(ComposerDraftStore.clear(_draftKey));
      setState(() {
        _lines.add(_DayChatLine(fromAi: false, text: text));
        _lines.add(
          const _DayChatLine(fromAi: true, text: AiConsentCopy.declined),
        );
      });
      _scrollToEnd();
      return;
    }
    _controller.clear();
    unawaited(ComposerDraftStore.clear(_draftKey));
    setState(() {
      _lines.add(_DayChatLine(fromAi: false, text: text));
      _busy = true;
    });
    _scrollToEnd();

    final agenda = widget.dayEvents.isEmpty
        ? 'No calendar items for this day.'
        : widget.dayEvents
            .map((e) => '- ${e.title} (${e.status.name})')
            .join('\n');

    try {
      final history = _lines
          .take(_lines.length - 1)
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

      final reply = await _rag.ask(
        'Selected day: $_dayKey\nAgenda:\n$agenda\n\nMember: $text',
        context: RagAskContext(
          surface: 'workspace',
          corridor:
              widget.session.corridor == Corridor.nigeria ? 'NG' : 'UK',
          pathway: widget.session.pathway?.name,
          readinessStage: widget.session.readinessStage,
          journeyEntryStageId: widget.session.journeyEntryStageId,
          passportNationality: widget.session.travelPassportNationality,
          nationalities: widget.session.nationalities,
          travelPassportNationality: widget.session.travelPassportNationality,
          travelPassportNationalities: widget.session.travelPassports,
          currentResidenceCountry: widget.session.currentResidenceCountry,
          destinationCountry: widget.session.destinationCountry,
          householdStatus: widget.session.householdStatus?.name,
          futureFamilySponsorship:
              widget.session.futureFamilySponsorship?.name,
          history: history,
        ),
      );
      if (!mounted) return;
      setState(() {
        _busy = false;
        _lines.add(_DayChatLine(fromAi: true, text: reply.text, appActions: reply.appActions));
        if (reply.workspaceActions.isNotEmpty) {
          _actions = reply.workspaceActions;
        }
      });
      _scrollToEnd();
    } catch (e) {
      debugPrint('workspace_day_chat: $e');
      if (!mounted) return;
      setState(() {
        _busy = false;
        _lines.add(
          const _DayChatLine(
            fromAi: true,
            text: 'I could not reach the guide just now. Try again in a moment.',
          ),
        );
      });
    }
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final chat = GudGideChatColors.of(context);
    final isToday = _sameDay(widget.selectedDay, DateTime.now());
    final header = isToday
        ? "TODAY'S CONVERSATION"
        : '${_prettyDay(widget.selectedDay).toUpperCase()} CONVERSATION';

    return Material(
      color: scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              header,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    letterSpacing: 0.8,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: scheme.primary,
                  ),
                ),
                Expanded(
                  child: Container(
                    height: 1,
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                    color: scheme.outlineVariant.withValues(alpha: 0.6),
                  ),
                ),
                AppIcon(GudgideIcon.aiSparkle, size: 14, color: GudGideColors.goldBright),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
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
                                      // Why: Apple 1.2 — Workspace AI must be reportable too.
                                      TextButton.icon(
                                        onPressed: () =>
                                            _openAiReport(line.text),
                                        icon: const AppIcon(
                                          GudgideIcon.flag,
                                          size: 16,
                                        ),
                                        label: const Text('Report this reply'),
                                      ),
                                    ],
                                  )
                                : Text(
                                    line.text,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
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
            if (_actions.isNotEmpty) ...[
              const SizedBox(height: 4),
              WorkspaceActionCard(
                actions: _actions,
                onChanged: () {
                  if (mounted) setState(() => _actions = const []);
                },
              ),
            ],
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    maxLength: 1000,
                    buildCounter: nearLimitCounter,
                    minLines: 1,
                    maxLines: 3,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(),
                    decoration: InputDecoration(
                      hintText: 'Message guide',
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
          ],
        ),
      ),
    );
  }

  static String _prettyDay(DateTime d) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${d.day} ${months[d.month - 1]}';
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
