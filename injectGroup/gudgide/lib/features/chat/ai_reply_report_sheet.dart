import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/services/member_report_service.dart';
import 'package:gudgide/widgets/keyboard_gap.dart';

/// Reasons offered for an AI guide reply. [key] matches the server allow-list
/// in functions/lib/aiReplyReports.js.
enum AiReplyReportReason {
  inaccurate('inaccurate', 'Wrong or misleading information'),
  unsafe('unsafe', 'Harmful or unsafe'),
  offensive('offensive', 'Offensive or disrespectful'),
  other('other', 'Something else');

  const AiReplyReportReason(this.key, this.label);

  final String key;
  final String label;
}

/// Embeddable AI reply report form — expand under the trigger, not a nested modal.
class AiReplyReportForm extends StatefulWidget {
  const AiReplyReportForm({
    super.key,
    required this.replyText,
    required this.reports,
    required this.onComplete,
    this.onCancel,
  });

  final String replyText;
  final MemberReportService reports;
  final ValueChanged<bool> onComplete;
  final VoidCallback? onCancel;

  @override
  State<AiReplyReportForm> createState() => _AiReplyReportFormState();
}

class _AiReplyReportFormState extends State<AiReplyReportForm> {
  final _noteController = TextEditingController();
  AiReplyReportReason? _selected;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final reason = _selected;
    if (reason == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.reports.reportAiReply(
        replyText: widget.replyText,
        reason: reason.key,
        note: _noteController.text.trim(),
      );
      if (!mounted) return;
      widget.onComplete(true);
    } catch (e) {
      debugPrint('ai_reply_report_failed: ${e.runtimeType}');
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'We could not send your report. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Report this reply',
                style: theme.textTheme.titleMedium,
              ),
            ),
            if (widget.onCancel != null)
              IconButton(
                tooltip: 'Close report',
                onPressed: _busy ? null : widget.onCancel,
                icon: const AppIcon(GudgideIcon.close),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'The team reads every report. Pick the reason that fits best.',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        for (final reason in AiReplyReportReason.values)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(reason.label),
            trailing: _selected == reason
                ? const AppIcon(GudgideIcon.checkCircle)
                : const AppIcon(GudgideIcon.radioOff),
            onTap: _busy ? null : () => setState(() => _selected = reason),
          ),
        TextField(
          controller: _noteController,
          enabled: !_busy,
          maxLength: 500,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Add a note (optional)',
            border: OutlineInputBorder(),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
        ],
        const SizedBox(height: 12),
        FilledButton(
          onPressed: _selected == null || _busy ? null : _submit,
          child: const Text('Send report'),
        ),
      ],
    );
  }
}

/// Standalone sheet wrapper. Prefer [AiReplyReportForm] expanded under the trigger.
class AiReplyReportSheet extends StatelessWidget {
  const AiReplyReportSheet({
    super.key,
    required this.replyText,
    required this.reports,
  });

  final String replyText;
  final MemberReportService reports;

  /// Resolves to true once the report was sent; null if the sheet was closed.
  static Future<bool?> open(
    BuildContext context, {
    required String replyText,
    required MemberReportService reports,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: false,
      builder: (ctx) {
        final bottomInset = MediaQuery.viewInsetsOf(ctx).bottom;
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              4,
              20,
              keyboardAwareGap(ctx) + bottomInset,
            ),
            child: SingleChildScrollView(
              child: AiReplyReportForm(
                replyText: replyText,
                reports: reports,
                onComplete: (sent) => Navigator.of(ctx).pop(sent),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return AiReplyReportForm(
      replyText: replyText,
      reports: reports,
      onComplete: (sent) => Navigator.of(context).pop(sent),
    );
  }
}
