import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/feedback_category.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/input_validators.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/journey/journey_end_feedback_draft.dart';
import 'package:gudgide/services/feedback_service.dart';
import 'package:gudgide/services/rag_client.dart';
import 'package:gudgide/widgets/ai_consent_gate.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/app_sheet_header.dart';
import 'package:gudgide/widgets/bot_avatar.dart';
import 'package:gudgide/widgets/chat_send_button.dart';
import 'package:gudgide/widgets/keyboard_gap.dart';
import 'package:gudgide/widgets/top_notice.dart';
import 'package:gudgide/widgets/validated_text_field.dart';

/// Mini companion chat that drafts Journey product feedback, then submits
/// through [FeedbackService] after the member confirms.
///
/// Why: Stage 7 congrats is the natural ask; Draft-style confirm mirrors Journey
/// (AI fills, member edits, then Submit) without changing task-sheet Draft rules.
class JourneyEndFeedbackSheet extends StatefulWidget {
  const JourneyEndFeedbackSheet({
    super.key,
    required this.session,
    this.stageTitle,
    this.ragClient,
    this.feedbackService,
  });

  final SessionState session;
  final String? stageTitle;
  final RagClient? ragClient;
  final FeedbackService? feedbackService;

  static Future<void> open(
    BuildContext context, {
    required SessionState session,
    String? stageTitle,
    RagClient? ragClient,
    FeedbackService? feedbackService,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: false,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final height = MediaQuery.sizeOf(ctx).height;
        return SizedBox(
          height: height * 0.92,
          child: JourneyEndFeedbackSheet(
            session: session,
            stageTitle: stageTitle,
            ragClient: ragClient,
            feedbackService: feedbackService,
          ),
        );
      },
    );
  }

  @override
  State<JourneyEndFeedbackSheet> createState() =>
      _JourneyEndFeedbackSheetState();
}

class _FeedbackChatLine {
  const _FeedbackChatLine({required this.fromAi, required this.text});

  final bool fromAi;
  final String text;
}

class _JourneyEndFeedbackSheetState extends State<JourneyEndFeedbackSheet> {
  static const _maxNoteLength = 2000;
  static const _botShape = BotShape.circle;

  late final RagClient _rag = widget.ragClient ?? RagClient();
  late final FeedbackService _feedback =
      widget.feedbackService ?? FeedbackService();

  final _input = TextEditingController();
  final _draft = TextEditingController();
  final _scroll = ScrollController();
  final _lines = <_FeedbackChatLine>[
    const _FeedbackChatLine(fromAi: true, text: kJourneyEndFeedbackWelcome),
  ];

  FeedbackCategory? _category = FeedbackCategory.praise;
  bool _busy = false;
  bool _submitting = false;
  bool _draftOpen = false;

  bool get _canSend => !_busy && !_submitting && _input.text.trim().isNotEmpty;

  bool get _canSubmit {
    if (_submitting || _busy) return false;
    if (_category == null) return false;
    return InputValidators.text(
      _draft.text,
      label: 'Feedback',
      maxLength: _maxNoteLength,
    ).isOk;
  }

  @override
  void dispose() {
    _input.dispose();
    _draft.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOut,
      );
    });
  }

  List<Map<String, String>> _historyForRag() => [
        for (final line in _lines)
          {
            'role': line.fromAi ? 'model' : 'user',
            'text': line.text,
          },
      ];

  Future<void> _send({String? forcedMessage}) async {
    final msg = (forcedMessage ?? _input.text).trim();
    if (msg.isEmpty || _busy || _submitting) return;

    final allowed = await ensureAiConsent(context: context, rag: _rag);
    if (!mounted) return;
    if (!allowed) {
      setState(() {
        _lines.add(_FeedbackChatLine(fromAi: false, text: msg));
        _lines.add(
          const _FeedbackChatLine(
            fromAi: true,
            text: 'No problem — you can skip feedback for now.',
          ),
        );
        _input.clear();
      });
      _scrollToEnd();
      return;
    }

    setState(() {
      _busy = true;
      _lines.add(_FeedbackChatLine(fromAi: false, text: msg));
      _input.clear();
    });
    _scrollToEnd();

    try {
      final history = _historyForRag();
      // Why: current user turn is already in _lines; pass prior turns only.
      final prior = history.length <= 1
          ? const <Map<String, String>>[]
          : history.sublist(0, history.length - 1);

      final reply = await _rag.ask(
        wrapJourneyEndFeedbackAsk(msg),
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
          history: prior,
        ),
      );
      if (!mounted) return;

      final parsed = parseJourneyEndFeedbackDraft(reply.text);
      setState(() {
        _busy = false;
        _lines.add(_FeedbackChatLine(fromAi: true, text: parsed.chatText));
        if (parsed.draft != null && parsed.draft!.isNotEmpty) {
          _draft.text = parsed.draft!;
          _draftOpen = true;
          if (parsed.category != null) {
            _category = parsed.category;
          }
        }
      });
      _scrollToEnd();
    } catch (e) {
      debugPrint('journey_end_feedback_chat: $e');
      if (!mounted) return;
      setState(() {
        _busy = false;
        _lines.add(
          const _FeedbackChatLine(
            fromAi: true,
            text:
                'I could not reach the guide just now. Try again, or write a short note yourself below.',
          ),
        );
        _draftOpen = true;
      });
      _scrollToEnd();
    }
  }

  Future<void> _requestDraft() async {
    await _send(
      forcedMessage:
          'Please draft my product feedback now from what I have shared.',
    );
  }

  Future<void> _submit() async {
    if (!_canSubmit) return;
    setState(() => _submitting = true);
    final note = _draft.text.trim();
    final result = await _feedback.submit(
      session: widget.session,
      menu: 'Journey',
      note: note,
      kind: 'feedback',
      category: (_category ?? FeedbackCategory.general).code,
    );
    if (!mounted) return;
    final messenger = TopNoticeMessenger.of(context);
    setState(() => _submitting = false);
    if (result.ok || result.localOnly) {
      Navigator.of(context).maybePop();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            result.ok
                ? 'Feedback sent — thank you'
                : (result.message ??
                    'Saved on this device only — team email may retry later'),
          ),
        ),
      );
      return;
    }
    messenger.showSnackBar(
      SnackBar(content: Text(result.message ?? 'Could not submit. Try again.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final chat = GudGideChatColors.of(context);
    const agency = true;
    final stageBit = (widget.stageTitle ?? '').trim();

    return Material(
      color: scheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSheetHeader(
            title: 'Journey feedback',
            subtitle: stageBit.isEmpty
                ? 'A quick chat, then you confirm'
                : 'After $stageBit',
            onBack: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              children: [
                for (final line in _lines) ...[
                  const SizedBox(height: 8),
                  _bubble(line: line, chat: chat, agency: agency),
                ],
                if (_busy) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const BotAvatar(
                        shape: _botShape,
                        size: 36,
                        animate: true,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: chat.bubbleFor(agency: agency),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            'Thinking…',
                            style: textTheme.bodyMedium?.copyWith(
                              color: chat.onBubbleFor(agency: agency),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                if (_draftOpen) ...[
                  const SizedBox(height: 16),
                  AppSectionCard(
                    title: 'Your feedback draft',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Edit anything, pick a category, then send to Feedback.',
                          style: textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final category in FeedbackCategory.values)
                              FilterChip(
                                label: Text(category.label),
                                selected: _category == category,
                                onSelected: _submitting
                                    ? null
                                    : (_) => setState(
                                          () => _category = category,
                                        ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _draft,
                          maxLines: 6,
                          maxLength: _maxNoteLength,
                          enabled: !_submitting,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            hintText: 'Your feedback',
                            border: OutlineInputBorder(),
                            alignLabelWithHint: true,
                          ),
                        ),
                        const SizedBox(height: 8),
                        FilledButton(
                          onPressed: _canSubmit ? _submit : null,
                          child: Text(
                            _submitting ? 'Sending…' : 'Send to Feedback',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                12,
                4,
                12,
                keyboardAwareGap(context, resting: 10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!_draftOpen)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: _busy || _submitting ? null : _requestDraft,
                        icon: const AppIcon(GudgideIcon.feedback, size: 18),
                        label: const Text('Draft my feedback'),
                      ),
                    ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _input,
                          minLines: 1,
                          maxLines: 3,
                          maxLength: 1000,
                          buildCounter: nearLimitCounter,
                          enabled: !_busy && !_submitting,
                          textInputAction: TextInputAction.send,
                          onChanged: (_) => setState(() {}),
                          onSubmitted: (_) {
                            if (_canSend) unawaited(_send());
                          },
                          decoration: const InputDecoration(
                            labelText: 'Reply here',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: ChatSendButton(
                          busy: _busy,
                          tooltip: _busy ? 'Thinking…' : 'Send',
                          onPressed: _canSend ? () => unawaited(_send()) : null,
                        ),
                      ),
                    ],
                  ),
                  TextButton(
                    onPressed: _submitting
                        ? null
                        : () => Navigator.of(context).maybePop(),
                    child: const Text('Not now'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bubble({
    required _FeedbackChatLine line,
    required GudGideChatColors chat,
    required bool agency,
  }) {
    final textTheme = Theme.of(context).textTheme;
    if (!line.fromAi) {
      return Align(
        alignment: Alignment.centerRight,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width * 0.82,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.secondaryContainer,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(line.text, style: textTheme.bodyMedium),
          ),
        ),
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const BotAvatar(shape: _botShape, size: 36, animate: false),
        const SizedBox(width: 8),
        Flexible(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: chat.bubbleFor(agency: agency),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              line.text,
              style: textTheme.bodyMedium?.copyWith(
                color: chat.onBubbleFor(agency: agency),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
