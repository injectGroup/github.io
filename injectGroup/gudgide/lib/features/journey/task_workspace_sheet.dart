import 'package:flutter/material.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/features/plan/plan_screen.dart';
import 'package:gudgide/services/journey_service.dart';
import 'package:image_picker/image_picker.dart';

/// Focused workspace for one Journey task (learn / submit / advisor).
class TaskWorkspaceSheet extends StatefulWidget {
  const TaskWorkspaceSheet({
    super.key,
    required this.session,
    required this.task,
    required this.journeyService,
  });

  final SessionState session;
  final JourneyTaskState task;
  final JourneyService journeyService;

  static Future<void> open(
    BuildContext context, {
    required SessionState session,
    required JourneyTaskState task,
    required JourneyService journeyService,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: TaskWorkspaceSheet(
          session: session,
          task: task,
          journeyService: journeyService,
        ),
      ),
    );
  }

  @override
  State<TaskWorkspaceSheet> createState() => _TaskWorkspaceSheetState();
}

class _TaskWorkspaceSheetState extends State<TaskWorkspaceSheet> {
  late final TextEditingController _text;
  String? _fileUrl;
  String? _trackChoice;
  bool _busy = false;
  String? _error;

  JourneyTaskDef get def => widget.task.def;

  @override
  void initState() {
    super.initState();
    _text = TextEditingController(text: widget.task.submissionText);
    _fileUrl = widget.task.attachedFileUrl.isEmpty
        ? null
        : widget.task.attachedFileUrl;
    _trackChoice = def.setsTrackValue;
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(def.title, style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            Text('Why it matters', style: theme.textTheme.labelLarge),
            const SizedBox(height: 4),
            Text(def.whyItMatters, style: theme.textTheme.bodyMedium),
            if (def.learnBody != null) ...[
              const SizedBox(height: 12),
              Text(def.learnBody!, style: theme.textTheme.bodyMedium),
            ],
            if (widget.task.aiAuditFeedback.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text('AI verification', style: theme.textTheme.labelLarge),
              Text(
                widget.task.aiAuditFeedback,
                style: theme.textTheme.bodySmall,
              ),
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
    );
  }

  String get _primaryLabel {
    switch (def.kind) {
      case JourneyTaskKind.learn:
        return 'Mark briefing complete';
      case JourneyTaskKind.advisorCheckpoint:
        return 'Open Plan / book advisor';
      default:
        return 'Submit for AI verification';
    }
  }

  List<Widget> _inputSection(ThemeData theme) {
    switch (def.kind) {
      case JourneyTaskKind.learn:
        return const [];
      case JourneyTaskKind.advisorCheckpoint:
        return [
          Text(
            'This is a human advisor checkpoint. Booking opens Plan (corridor billing).',
            style: theme.textTheme.bodySmall,
          ),
        ];
      case JourneyTaskKind.calculator:
        return [
          Text('Select track outcome', style: theme.textTheme.labelLarge),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: _trackOptions()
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
          TextField(
            controller: _text,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              labelText: 'Notes / calculation summary',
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
            decoration: const InputDecoration(
              labelText: 'Your submission',
              border: OutlineInputBorder(),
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
            icon: const Icon(Icons.upload_file),
            label: Text(
              _fileUrl == null ? 'Upload to Relocation vault' : 'Replace file',
            ),
          ),
          if (_fileUrl != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Attached',
                style: theme.textTheme.bodySmall,
              ),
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
      return const [
        ('solo', 'Solo arrival'),
        ('family', 'Family arrival'),
      ];
    }
    if (key == 'career_track') {
      return const [
        ('corporate_clinical', 'Corporate / clinical'),
        ('side_hustle', 'Side-hustle / contracting'),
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

      await widget.journeyService.submitTask(
        session: widget.session,
        task: widget.task,
        submissionText: _text.text.trim(),
        attachedFileUrl: _fileUrl,
        calculatorChoiceTrackValue: _trackChoice,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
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
