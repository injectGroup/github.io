import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/core/member_report_rules.dart';
import 'package:gudgide/services/community_chat_service.dart';
import 'package:gudgide/services/member_report_service.dart';
import 'package:gudgide/widgets/keyboard_gap.dart';

/// What the member did from the report form. Null means they closed without acting.
enum MemberReportOutcome { reported, blocked }

/// Report / block form for one community message.
///
/// Why: embed under the trigger (member card, composer panel) so a sheet never
/// opens a second modal. [MemberReportSheet.open] remains for rare standalone use.
class MemberReportForm extends StatefulWidget {
  const MemberReportForm({
    super.key,
    required this.message,
    required this.roomId,
    required this.blockerUid,
    required this.reports,
    required this.onComplete,
    this.onCancel,
    this.compact = false,
  });

  final RoomMessage message;
  final String roomId;
  final String blockerUid;
  final MemberReportService reports;
  final ValueChanged<MemberReportOutcome> onComplete;
  final VoidCallback? onCancel;
  final bool compact;

  @override
  State<MemberReportForm> createState() => _MemberReportFormState();
}

class _MemberReportFormState extends State<MemberReportForm> {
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
      widget.onComplete(MemberReportOutcome.reported);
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
      widget.onComplete(MemberReportOutcome.blocked);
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
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Report this message',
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
          maxLines: widget.compact ? 2 : 2,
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
    );
  }
}

/// Standalone bottom sheet wrapper around [MemberReportForm].
///
/// Prefer embedding [MemberReportForm] under the trigger when a sheet is
/// already open (member card) or when expanding above the composer.
class MemberReportSheet extends StatelessWidget {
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
              child: MemberReportForm(
                message: message,
                roomId: roomId,
                blockerUid: blockerUid,
                reports: reports,
                onComplete: (outcome) => Navigator.of(ctx).pop(outcome),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return MemberReportForm(
      message: message,
      roomId: roomId,
      blockerUid: blockerUid,
      reports: reports,
      onComplete: (outcome) => Navigator.of(context).pop(outcome),
    );
  }
}
