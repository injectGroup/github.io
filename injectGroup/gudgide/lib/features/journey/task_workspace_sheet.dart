import 'package:flutter/material.dart';
import 'package:gudgide/core/ai_message_format.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/journey/journey_collect_fields.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/features/plan/plan_screen.dart';
import 'package:gudgide/features/workspace/workspace_action_card.dart';
import 'package:gudgide/services/journey_service.dart';
import 'package:gudgide/services/rag_client.dart';
import 'package:gudgide/widgets/ai_message_text.dart';
import 'package:gudgide/widgets/app_action_chips.dart';
import 'package:gudgide/widgets/app_sheet_header.dart';
import 'package:image_picker/image_picker.dart';

/// Focused workspace for one Journey task (learn / submit / advisor + companion).
class TaskWorkspaceSheet extends StatefulWidget {
  const TaskWorkspaceSheet({
    super.key,
    required this.session,
    required this.task,
    required this.journeyService,
    this.isBackfill = false,
  });

  final SessionState session;
  final JourneyTaskState task;
  final JourneyService journeyService;
  final bool isBackfill;

  /// Returns `true` when submit succeeded (Journey confetti / Trailblazer prompt).
  static Future<bool?> open(
    BuildContext context, {
    required SessionState session,
    required JourneyTaskState task,
    required JourneyService journeyService,
    bool isBackfill = false,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: TaskWorkspaceSheet(
          session: session,
          task: task,
          journeyService: journeyService,
          isBackfill: isBackfill,
        ),
      ),
    );
  }

  @override
  State<TaskWorkspaceSheet> createState() => _TaskWorkspaceSheetState();
}

class _TaskWorkspaceSheetState extends State<TaskWorkspaceSheet> {
  late final TextEditingController _text;
  late final TextEditingController _companionInput;
  String? _fileUrl;
  String? _trackChoice;
  bool _busy = false;
  bool _companionBusy = false;
  bool _companionOpen = false;
  String? _error;
  List<Map<String, String>> _companionAppActions = const [];
  List<WorkspaceAiAction> _workspaceActions = const [];
  final _rag = RagClient();
  final _history = <Map<String, String>>[];

  JourneyTaskDef get def => widget.task.def;

  @override
  void initState() {
    super.initState();
    _text = TextEditingController(text: widget.task.submissionText);
    _companionInput = TextEditingController();
    _fileUrl = widget.task.attachedFileUrl.isEmpty
        ? null
        : widget.task.attachedFileUrl;
    _trackChoice = def.setsTrackValue;
    // Why: proactive companion greeting without a Vertex call on every open (cost).
    _companionOpen = true;
    _restoreCompanionHistory();
  }

  void _restoreCompanionHistory() {
    _history.clear();
    for (final turn in widget.task.companionHistory) {
      _history.add({'role': turn.role, 'text': turn.text});
    }
    if (_history.isEmpty) {
      _history.add({'role': 'model', 'text': _localGreeting()});
    }
  }

  String _localGreeting() {
    // Why: credential audits often continue facts already shared in overview.
    if (def.id == 's1-workers-credential-audit') {
      return 'Ready when you are — I will use what you already shared earlier '
          'in this Journey and only ask what is still missing for qualifications '
          'and salary. When we finish, I will tell you to tap $_primaryLabel.';
    }
    return 'Ready when you are — ask or reply about this step. '
        'When we reach the end, I will tell you to tap $_primaryLabel '
        'so you can continue.';
  }

  /// Why: if the model forgets the CTA, still name the button and next step.
  String _ensureEndOfProcessCue(String modelText) {
    final lower = modelText.toLowerCase();
    final mentionsAction = lower.contains(_primaryLabel.toLowerCase()) ||
        lower.contains('submit for a check') ||
        lower.contains('mark as read') ||
        lower.contains('book advisor');
    if (mentionsAction) return modelText;
    return '$modelText\n\n'
        'That is the end of this process. Tap $_primaryLabel on this sheet '
        'to submit and continue to the next task. When this stage is fully '
        'checked, the next Journey stage unlocks.';
  }

  @override
  void dispose() {
    _text.dispose();
    _companionInput.dispose();
    super.dispose();
  }

  void _close() => Navigator.of(context).maybePop();

  String get _headerSubtitle {
    if (widget.isBackfill) return 'Catch up · rough timeline';
    switch (def.kind) {
      case JourneyTaskKind.learn:
        return 'Journey · Learn';
      case JourneyTaskKind.submitText:
        return 'Journey · Answer';
      case JourneyTaskKind.submitFile:
        return 'Journey · Upload';
      case JourneyTaskKind.calculator:
        return 'Journey · Choose';
      case JourneyTaskKind.advisorCheckpoint:
        return 'Journey · Advisor check';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppSheetHeader(
              title: widget.isBackfill
                  ? 'How long did this stage take you?'
                  : def.title,
              subtitle: _headerSubtitle,
              onBack: _close,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.isBackfill) ...[
                    Text(
                      'A rough answer is fine — weeks or months. You do not need '
                      'every document again. Personal details stay private.',
                      style: GudGideChromeText.body(context),
                    ),
                    const SizedBox(height: 8),
                  ],
                  // Why: info chrome like Chat guidelines — form + actions stay full contrast.
                  Text(
                    widget.isBackfill ? 'Why we ask' : 'Why it matters',
                    style: GudGideChromeText.sectionTitle(context),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    def.whyItMatters,
                    style: GudGideChromeText.body(context),
                  ),
                  if (def.learnBody != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      def.learnBody!,
                      style: GudGideChromeText.body(context),
                    ),
                  ],
                  if (widget.task.aiAuditFeedback.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      'AI verification',
                      style: GudGideChromeText.sectionTitle(context),
                    ),
                    Text(
                      widget.task.aiAuditFeedback,
                      style: GudGideChromeText.description(context),
                    ),
                  ],
                  const SizedBox(height: 12),
                  _companionBanner(theme),
                  if (_companionOpen) ...[
                    const SizedBox(height: 8),
                    _companionPanel(theme),
                  ],
                  const SizedBox(height: 16),
                  ..._inputSection(theme),
                  if (_error != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _error!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _busy ? null : _onPrimary,
                    child: Text(_busy ? 'Working…' : _primaryLabel),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _companionBanner(ThemeData theme) {
    return Material(
      color: theme.colorScheme.primaryContainer.withValues(alpha: 0.45),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => setState(() => _companionOpen = !_companionOpen),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              AppIcon(GudgideIcon.aiSparkle, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _companionOpen
                      ? 'Journey companion'
                      : 'Talk with your Journey companion — stay here',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              AppIcon(
                _companionOpen ? GudgideIcon.collapse : GudgideIcon.expand,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _companionPanel(ThemeData theme) {
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Why: full thread so refresh still shows progress (not only last reply).
        for (final turn in _history) ...[
          const SizedBox(height: 8),
          Align(
            alignment: turn['role'] == 'user'
                ? Alignment.centerRight
                : Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: turn['role'] == 'user'
                      ? scheme.primaryContainer.withValues(alpha: 0.55)
                      : scheme.surfaceContainerHighest.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: AiMessageText(
                    turn['text'] ?? '',
                    color: scheme.onSurface,
                    baseStyle: theme.textTheme.bodyMedium,
                  ),
                ),
              ),
            ),
          ),
        ],
        if (_companionAppActions.isNotEmpty) ...[
          const SizedBox(height: 8),
          AppActionChips(actions: _companionAppActions),
        ],
        if (_workspaceActions.isNotEmpty) ...[
          const SizedBox(height: 8),
          WorkspaceActionCard(
            actions: _workspaceActions,
            onChanged: () => setState(() {}),
          ),
        ],
        const SizedBox(height: 8),
        TextField(
          controller: _companionInput,
          minLines: 1,
          maxLines: 3,
          decoration: const InputDecoration(
            // Why: companion may ask first — copy covers ask and reply turns.
            labelText: 'Message Journey companion',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (_) => _sendCompanionMessage(),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.tonal(
            onPressed: _companionBusy ? null : _sendCompanionMessage,
            child: Text(_companionBusy ? 'Thinking…' : 'Send'),
          ),
        ),
      ],
    );
  }

  Future<void> _sendCompanionMessage() async {
    final msg = _companionInput.text.trim();
    if (msg.isEmpty || _companionBusy) return;
    setState(() {
      _companionBusy = true;
      _error = null;
      _history.add({'role': 'user', 'text': msg});
      _companionInput.clear();
    });
    try {
      final reply = await _rag.ask(
        msg,
        context: RagAskContext(
          surface: 'journey',
          stage: def.stageId,
          corridor: widget.session.corridor == Corridor.nigeria ? 'NG' : 'UK',
          pathway: widget.session.pathway?.name,
          readinessStage: widget.session.readinessStage,
          journeyEntryStageId: widget.session.journeyEntryStageId,
          passportNationality: widget.session.travelPassportNationality,
          nationalities: widget.session.nationalities,
          travelPassportNationality: widget.session.travelPassportNationality,
          currentResidenceCountry: widget.session.currentResidenceCountry,
          destinationCountry: widget.session.destinationCountry,
          householdStatus: widget.session.householdStatus?.name,
          futureFamilySponsorship: widget.session.futureFamilySponsorship?.name,
          history: List.from(_history),
          journeyTaskId: widget.task.id,
          journeyTaskTitle: def.title,
          journeyTaskWhy: def.whyItMatters,
          journeyTaskLearnBody: def.learnBody,
          journeyTaskKind: def.kind.name,
          journeyPrimaryAction: _primaryLabel,
          journeyCollectFields: resolveJourneyCollectFields(def),
        ),
      );
      if (!mounted) return;
      final autofill = reply.extract?['autofillText']?.trim();
      var modelText = reply.text;
      if (autofill != null && autofill.isNotEmpty) {
        modelText =
            '$modelText\n\n—\nSuggested draft:\n${aiMessagePlainText(autofill)}';
      }
      if (reply.stageComplete) {
        modelText = _ensureEndOfProcessCue(modelText);
      }
      if (reply.offline && !modelText.contains('offline')) {
        modelText = '$modelText\n\n(Limited connection — cached guidance.)';
      }
      _history.add({'role': 'model', 'text': modelText});
      if (_history.length > kJourneyCompanionHistoryMaxTurns) {
        _history.removeRange(
          0,
          _history.length - kJourneyCompanionHistoryMaxTurns,
        );
      }
      if (autofill != null &&
          autofill.isNotEmpty &&
          _text.text.trim().isEmpty) {
        _text.text = aiMessagePlainText(autofill);
      }
      setState(() {
        _companionAppActions = reply.appActions;
        _companionBusy = false;
        if (reply.workspaceActions.isNotEmpty) {
          _workspaceActions = reply.workspaceActions;
        }
      });
      // Why: local greeting is free UI chrome — do not persist it as a chat turn.
      final toSave = [
        for (final t in _history)
          if (!(t['role'] == 'model' && t['text'] == _localGreeting())) t,
      ];
      await widget.journeyService.saveCompanionHistory(
        session: widget.session,
        task: widget.task,
        history: toSave,
      );
    } catch (e) {
      debugPrint('journey_companion_failed: $e');
      if (!mounted) return;
      setState(() {
        _companionBusy = false;
        _error = 'Companion unavailable right now. Try again in a moment.';
      });
    } finally {
      // Why: never leave Send stuck on Thinking… after network/auth hangs.
      if (mounted && _companionBusy) {
        setState(() => _companionBusy = false);
      }
    }
  }

  String get _primaryLabel {
    if (widget.isBackfill) return 'Save my timeline';
    switch (def.kind) {
      case JourneyTaskKind.learn:
        return 'Mark as read';
      case JourneyTaskKind.advisorCheckpoint:
        return 'Open Plan / book advisor';
      default:
        return 'Submit for a check';
    }
  }

  List<Widget> _inputSection(ThemeData theme) {
    switch (def.kind) {
      case JourneyTaskKind.learn:
        return const [];
      case JourneyTaskKind.advisorCheckpoint:
        return [
          Text(
            'This step books a human advisor. It opens Plan for corridor billing.',
            style: GudGideChromeText.body(context),
          ),
        ];
      case JourneyTaskKind.calculator:
        // Why: a single chip is not a choice — companion + notes cover intent.
        final trackOptions = _trackOptions();
        final showTrackPicker = trackOptions.length > 1;
        return [
          if (showTrackPicker) ...[
            Text(
              'Choose your path',
              style: GudGideChromeText.sectionTitle(context),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: trackOptions
                  .map(
                    (o) => ChoiceChip(
                      label: Text(o.$2),
                      selected: _trackChoice == o.$1,
                      onSelected: (_) => setState(() => _trackChoice = o.$1),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 12),
          ],
          TextField(
            controller: _text,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              labelText: 'Notes (optional)',
              border: OutlineInputBorder(),
            ),
          ),
        ];
      case JourneyTaskKind.submitText:
        return [
          TextField(
            controller: _text,
            minLines: 4,
            maxLines: 8,
            decoration: InputDecoration(
              labelText: widget.isBackfill
                  ? 'Rough timeline (for example: 3 months)'
                  : 'Your answer',
              border: const OutlineInputBorder(),
            ),
          ),
        ];
      case JourneyTaskKind.submitFile:
        return [
          TextField(
            controller: _text,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Caption / notes (optional)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _busy ? null : _pickFile,
            icon: const AppIcon(GudgideIcon.uploadFile),
            label: Text(
              _fileUrl == null ? 'Upload to Relocation vault' : 'Replace file',
            ),
          ),
          if (_fileUrl != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('Attached', style: theme.textTheme.bodySmall),
            ),
        ];
    }
  }

  List<(String, String)> _trackOptions() {
    final key = def.setsTrackKey;
    if (key == 'funding_track') {
      return const [
        ('self_funded', 'Self-funded'),
        ('capital_sponsorship', 'Capital / sponsorship'),
      ];
    }
    if (key == 'arrival_track') {
      return const [('solo', 'Solo arrival'), ('family', 'Family arrival')];
    }
    if (key == 'career_track') {
      return const [
        ('corporate_clinical', 'Corporate / clinical'),
        ('side_hustle', 'Side-hustle / contracting'),
      ];
    }
    if (key == 'citizen_track') {
      return const [
        ('first_move', 'First move to the UK'),
        ('returning', 'Returning after living abroad'),
      ];
    }
    final fallback = def.setsTrackValue ?? 'default';
    return [(fallback, fallback.replaceAll('_', ' '))];
  }

  Future<void> _pickFile() async {
    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 2000,
        imageQuality: 85,
      );
      if (picked == null) {
        setState(() => _busy = false);
        return;
      }
      final bytes = await picked.readAsBytes();
      if (bytes.isEmpty) {
        setState(() => _busy = false);
        return;
      }
      final url = await widget.journeyService.uploadVaultFile(
        bytes: bytes,
        taskId: widget.task.id,
        contentType: 'image/jpeg',
        fileName: picked.name,
      );
      setState(() {
        _fileUrl = url;
        _busy = false;
      });
    } catch (e) {
      setState(() {
        _busy = false;
        _error = 'Upload failed. Try again or paste a note instead.';
      });
      debugPrint('vault_upload_failed: $e');
    }
  }

  Future<void> _onPrimary() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (def.kind == JourneyTaskKind.advisorCheckpoint) {
        await widget.journeyService.completeAdvisorCheckpoint(
          session: widget.session,
          task: widget.task,
        );
        if (!mounted) return;
        Navigator.of(context).pop();
        await PlanScreen.open(context, widget.session);
        return;
      }

      if (widget.isBackfill) {
        await widget.journeyService.submitBackfill(
          session: widget.session,
          task: widget.task,
          submissionText: _text.text.trim(),
        );
      } else {
        await widget.journeyService.submitTask(
          session: widget.session,
          task: widget.task,
          submissionText: _text.text.trim(),
          attachedFileUrl: _fileUrl,
          calculatorChoiceTrackValue: _trackChoice,
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      setState(() {
        _error = e.toString().contains('coming_soon')
            ? 'This stage is Coming soon.'
            : 'Could not submit. Check your connection and try again.';
        _busy = false;
      });
      debugPrint('task_submit_failed: $e');
    }
  }
}
