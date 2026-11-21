import 'package:flutter/material.dart';
import 'package:gudgide/services/member_report_review_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// Admin: member reports on chat messages. Shows the AI first-pass decision
/// and lets staff keep the message visible or hide it.
class MemberReportsPanel extends StatefulWidget {
  const MemberReportsPanel({super.key, this.service});

  final MemberReportReviewService? service;

  @override
  State<MemberReportsPanel> createState() => _MemberReportsPanelState();
}

class _MemberReportsPanelState extends State<MemberReportsPanel> {
  late final MemberReportReviewService _service =
      widget.service ?? MemberReportReviewService();
  final Set<String> _busyIds = <String>{};

  Future<void> _decide(MemberReportCase item, MemberReportAction action) async {
    if (_busyIds.contains(item.id)) return;
    setState(() => _busyIds.add(item.id));
    final result = await _service.setOutcome(caseId: item.id, action: action);
    if (!mounted) return;
    setState(() => _busyIds.remove(item.id));
    TopNoticeMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.message ?? (result.ok ? 'Done' : 'Failed'))),
    );
  }

  String _aiLine(MemberReportCase item) {
    switch (item.aiStatus) {
      case 'ok':
        final reason = item.aiReason ?? '';
        if (item.aiDecision == 'hide') {
          return item.aiApplied
              ? 'AI hid this message: $reason'
              : 'AI suggested hiding this message: $reason';
        }
        return 'AI kept this message visible: $reason';
      case 'failed':
        return 'AI review did not finish, so the message is still visible. Please decide.';
      case 'skipped':
        return 'AI did not review this report.';
      default:
        return 'AI review in progress…';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppSectionCard(
      title: 'Member reports',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Reported chat messages. The AI gives a first decision. '
            'Confirm it or change it. Every decision closes the report.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          StreamBuilder<List<MemberReportCase>>(
            stream: _service.watchOpenCases(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Text(
                  'Could not load reports: ${snapshot.error}',
                  style: theme.textTheme.bodyMedium,
                );
              }
              if (snapshot.connectionState == ConnectionState.waiting &&
                  !snapshot.hasData) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final items = snapshot.data ?? const <MemberReportCase>[];
              if (items.isEmpty) {
                return const Text('No member reports waiting for review.');
              }
              return Column(
                children: [
                  for (final item in items) ...[
                    Material(
                      color: theme.colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              item.ruleLabel,
                              style: theme.textTheme.titleMedium,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Room: ${item.roomId}',
                              style: theme.textTheme.labelMedium,
                            ),
                            const SizedBox(height: 8),
                            Text(item.messageText),
                            if (item.reporterNote.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                'Reporter note: ${item.reporterNote}',
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                            const SizedBox(height: 8),
                            Text(
                              _aiLine(item),
                              style: theme.textTheme.labelLarge,
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                FilledButton(
                                  onPressed: _busyIds.contains(item.id)
                                      ? null
                                      : () => _decide(
                                            item,
                                            MemberReportAction.show,
                                          ),
                                  child: Text(
                                    _busyIds.contains(item.id)
                                        ? 'Working…'
                                        : 'Keep visible',
                                  ),
                                ),
                                OutlinedButton(
                                  onPressed: _busyIds.contains(item.id)
                                      ? null
                                      : () => _decide(
                                            item,
                                            MemberReportAction.hide,
                                          ),
                                  child: const Text('Hide message'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
