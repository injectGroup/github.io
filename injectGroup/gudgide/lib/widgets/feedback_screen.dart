import 'package:gudgide/core/feedback_category.dart';
import 'package:gudgide/core/input_validators.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/services/feedback_service.dart';
import 'package:gudgide/features/journey/journey_chat_document_attach.dart';
import 'package:gudgide/features/workspace/workspace_document_capture.dart';
import 'package:gudgide/features/workspace/workspace_document_pickers.dart';
import 'package:gudgide/features/workspace/workspace_document_scan_flow.dart';
import 'package:gudgide/widgets/keyboard_gap.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// Full-screen menu feedback / email-operators (replaces modal + mailto).
class FeedbackScreen extends StatefulWidget {
  const FeedbackScreen({
    super.key,
    required this.session,
    required this.menu,
    this.kind = 'feedback',
    this.feedbackService,
  });

  final SessionState session;
  final String menu;

  /// `feedback` or `email_operators`.
  final String kind;
  final FeedbackService? feedbackService;

  static Future<void> open(
    BuildContext context,
    SessionState session,
    String menu, {
    String kind = 'feedback',
    FeedbackService? feedbackService,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => FeedbackScreen(
          session: session,
          menu: menu,
          kind: kind,
          feedbackService: feedbackService,
        ),
      ),
    );
  }

  @override
  State<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends State<FeedbackScreen> {
  final _controller = TextEditingController();
  late final FeedbackService _feedback =
      widget.feedbackService ?? FeedbackService();
  final _screenshots = <Uint8List>[];
  FeedbackCategory? _category;
  bool _busy = false;
  String? _attachError;

  static const int _maxNoteLength = 2000;

  bool get _isOperators => widget.kind == 'email_operators';

  bool get _canSubmit =>
      !_busy &&
      (_isOperators || _category != null) &&
      InputValidators.text(
        _controller.text,
        label: 'Feedback',
        maxLength: _maxNoteLength,
      ).isOk;

  bool get _canAttachMore =>
      _screenshots.length < FeedbackService.maxScreenshots;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _addScreenshot() async {
    if (_busy || !_canAttachMore) return;
    setState(() => _attachError = null);
    try {
      // Why: same Upload options sheet as chat/Documents — never bare Photos.
      final captureKind =
          await WorkspaceDocumentPickers.promptCaptureKind(context);
      if (captureKind == null || !mounted) return;
      final kind = workspaceDocCaptureKindFromChoice(captureKind);
      if (kind == WorkspaceDocCaptureKind.video ||
          kind == WorkspaceDocCaptureKind.files) {
        final result = await JourneyChatDocumentAttach.promptAndUpload(
          context,
          session: widget.session,
          preselectedCaptureKind: captureKind,
        );
        if (!mounted) return;
        if (result != null) {
          TopNoticeMessenger.of(context).showSnackBar(
            SnackBar(content: Text(result.confirmationLabel)),
          );
        }
        return;
      }
      final captured = await WorkspaceDocumentScanFlow.captureAndEdit(
        context,
        kind: kind,
        editTitle: 'Edit screenshot',
      );
      if (captured == null || !mounted) return;
      final bytes = captured.bytes;
      if (bytes.isEmpty || !captured.isImage) {
        setState(
          () => _attachError = 'Use an image screenshot.',
        );
        return;
      }
      if (bytes.lengthInBytes > FeedbackService.maxScreenshotBytes) {
        setState(
          () => _attachError = 'That screenshot is too large. Pick a smaller one.',
        );
        return;
      }
      setState(() => _screenshots.add(bytes));
    } catch (e) {
      debugPrint('feedback_screenshot_pick_failed: $e');
      if (!mounted) return;
      setState(
        () => _attachError = 'Could not add that screenshot. Try again.',
      );
    }
  }

  Future<void> _submit() async {
    final note = _controller.text.trim();
    if (!_canSubmit) return;
    setState(() => _busy = true);
    final result = await _feedback.submit(
      session: widget.session,
      menu: widget.menu,
      note: note,
      kind: widget.kind,
      category: _isOperators
          ? FeedbackCategory.general.code
          : (_category ?? FeedbackCategory.general).code,
      screenshots: List.of(_screenshots),
    );
    if (!mounted) return;
    // Why: capture messenger before pop — this route's context is disposed after.
    final messenger = TopNoticeMessenger.of(context);
    Navigator.of(context).pop();
    final screenshotsLost = _screenshots.length > result.screenshotsSaved;
    final okCopy = _isOperators
        ? 'Message sent — thank you'
        : 'Feedback sent — thank you';
    final okWithShotsCopy = screenshotsLost && _screenshots.isNotEmpty
        ? '$okCopy (some screenshots could not be attached)'
        : okCopy;
    final failCopy = result.localOnly
        ? (result.message ??
            'Saved on this device only — team email may retry later')
        : (result.message ?? 'Could not submit. Try again.');
    messenger.showSnackBar(
      SnackBar(content: Text(result.ok ? okWithShotsCopy : failCopy)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isOperators ? 'Email operators' : 'Feedback · ${widget.menu}',
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            12,
            16,
            keyboardAwareGap(context, resting: 24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _isOperators
                    ? 'Write your message for the operators team.'
                    : 'Tell us what works and what does not, and share your ideas with us.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              if (!_isOperators) ...[
                const SizedBox(height: 16),
                Text(
                  'What kind of feedback is this?',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final category in FeedbackCategory.values)
                      FilterChip(
                        label: Text(category.label),
                        selected: _category == category,
                        onSelected: _busy
                            ? null
                            : (_) => setState(() => _category = category),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              Expanded(
                child: TextField(
                  controller: _controller,
                  autofocus: true,
                  maxLines: null,
                  expands: true,
                  maxLength: _maxNoteLength,
                  enabled: !_busy,
                  onChanged: (_) => setState(() {}),
                  textAlignVertical: TextAlignVertical.top,
                  decoration: InputDecoration(
                    hintText: _isOperators
                        ? 'Your message to operators'
                        : 'Your feedback',
                    border: const OutlineInputBorder(),
                    alignLabelWithHint: true,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _ScreenshotStrip(
                screenshots: _screenshots,
                enabled: !_busy,
                canAddMore: _canAttachMore,
                errorText: _attachError,
                onAdd: _addScreenshot,
                onRemove: (index) =>
                    setState(() => _screenshots.removeAt(index)),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _canSubmit ? _submit : null,
                child: Text(_busy ? 'Sending…' : 'Submit'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScreenshotStrip extends StatelessWidget {
  const _ScreenshotStrip({
    required this.screenshots,
    required this.enabled,
    required this.canAddMore,
    required this.onAdd,
    required this.onRemove,
    this.errorText,
  });

  final List<Uint8List> screenshots;
  final bool enabled;
  final bool canAddMore;
  final String? errorText;
  final VoidCallback onAdd;
  final ValueChanged<int> onRemove;

  static const double _thumbSize = 72;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (var i = 0; i < screenshots.length; i++)
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.memory(
                      screenshots[i],
                      width: _thumbSize,
                      height: _thumbSize,
                      fit: BoxFit.cover,
                      semanticLabel: 'Screenshot ${i + 1}',
                    ),
                  ),
                  Positioned(
                    // Why: kept inside the thumbnail bounds so the tap target is hit-testable.
                    top: 0,
                    right: 0,
                    child: IconButton.filledTonal(
                      visualDensity: VisualDensity.compact,
                      iconSize: 16,
                      tooltip: 'Remove screenshot ${i + 1}',
                      onPressed: enabled ? () => onRemove(i) : null,
                      icon: const AppIcon(GudgideIcon.close),
                    ),
                  ),
                ],
              ),
            if (canAddMore)
              OutlinedButton.icon(
                onPressed: enabled ? onAdd : null,
                icon: const AppIcon(GudgideIcon.image),
                label: Text(
                  screenshots.isEmpty ? 'Add screenshot' : 'Add another',
                ),
              ),
          ],
        ),
        if (errorText != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              errorText!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ),
      ],
    );
  }
}

/// Opens the feedback screen for a menu area.
Future<void> showMenuFeedback(
  BuildContext context,
  SessionState session,
  String menu, {
  String kind = 'feedback',
}) {
  return FeedbackScreen.open(context, session, menu, kind: kind);
}
