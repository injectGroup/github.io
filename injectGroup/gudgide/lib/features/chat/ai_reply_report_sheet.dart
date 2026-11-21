import 'package:flutter/material.dart';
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

/// Bottom sheet for flagging one AI guide reply.
///
/// Why: Apple 1.2 treats AI output as user-facing content, so people need a way
/// to tell the team about a reply that is offensive or harmful.
class AiReplyReportSheet extends StatefulWidget {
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
      showDragHandle: true,
      builder: (_) =>
          AiReplyReportSheet(replyText: replyText, reports: reports),
    );
  }

  @override
  State<AiReplyReportSheet> createState() => _AiReplyReportSheetState();
}

class _AiReplyReportSheetState extends State<AiReplyReportSheet> {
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
      Navigator.of(context).pop(true);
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
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          4,
          20,
          keyboardAwareGap(context) + bottomInset,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Report this reply', style: theme.textTheme.titleMedium),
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
          ),
        ),
      ),
    );
  }
}
