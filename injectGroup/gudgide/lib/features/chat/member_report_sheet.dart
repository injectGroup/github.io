import 'package:flutter/material.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/core/member_report_rules.dart';
import 'package:gudgide/services/community_chat_service.dart';
import 'package:gudgide/services/member_report_service.dart';
import 'package:gudgide/widgets/keyboard_gap.dart';

/// What the member did from the sheet. Null from [MemberReportSheet.open] means
/// they closed it without acting.
enum MemberReportOutcome { reported, blocked }

/// Bottom sheet for reporting one community message, or blocking its author.
///
/// Why: Apple 1.2 needs a way to report objectionable content and to block the
/// abusive user, with the report reaching the team. The sheet picks a rule and
/// sends it through [MemberReportService].
class MemberReportSheet extends StatefulWidget {
  const MemberReportSheet({
    super.key,
    required this.message,
    required this.roomId,
    required this.blockerUid,
    required this.reports,
  });

  final RoomMessage message;
  final String roomId;
  final String blockerUid;
  final MemberReportService reports;

  static Future<MemberReportOutcome?> open(
    BuildContext context, {
    required RoomMessage message,
    required String roomId,
    required String blockerUid,
    required MemberReportService reports,
  }) {
    return showModalBottomSheet<MemberReportOutcome>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => MemberReportSheet(
        message: message,
        roomId: roomId,
        blockerUid: blockerUid,
        reports: reports,
      ),
    );
  }

  @override
  State<MemberReportSheet> createState() => _MemberReportSheetState();
}

class _MemberReportSheetState extends State<MemberReportSheet> {
  final _noteController = TextEditingController();
  MemberReportRule? _selected;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _submitReport() async {
    final rule = _selected;
    if (rule == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.reports.reportMessage(
        roomId: widget.roomId,
        messageId: widget.message.id,
        rule: rule,
        note: _noteController.text.trim(),
      );
      if (!mounted) return;
      Navigator.of(context).pop(MemberReportOutcome.reported);
    } catch (e) {
      debugPrint('member_report_failed: ${e.runtimeType}');
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'We could not send your report. Please try again.';
      });
    }
  }

  Future<void> _blockMember() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.reports.blockMember(
        blockerUid: widget.blockerUid,
        targetUid: widget.message.authorId,
      );
      if (!mounted) return;
      Navigator.of(context).pop(MemberReportOutcome.blocked);
    } catch (e) {
      debugPrint('member_block_failed: ${e.runtimeType}');
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'We could not block this member. Please try again.';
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
              Text('Report this message', style: theme.textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(
                'The team reads every report. Pick the reason that fits best.',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              for (final rule in MemberReportRule.values)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(rule.label),
                  trailing: _selected == rule
                      ? const AppIcon(GudgideIcon.checkCircle)
                      : const AppIcon(GudgideIcon.radioOff),
                  onTap: _busy ? null : () => setState(() => _selected = rule),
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
                onPressed: _selected == null || _busy ? null : _submitReport,
                child: const Text('Send report'),
              ),
              const SizedBox(height: 4),
              TextButton(
                onPressed: _busy ? null : _blockMember,
                child: const Text('Block this member'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
