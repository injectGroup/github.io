import 'package:flutter/material.dart';
import 'package:gudgide/services/escalation_queue_service.dart';
import 'package:gudgide/widgets/admin_member_label.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// HITL / AI-reply / knowledge escalations (excluding member_report).
class EscalationQueuePanel extends StatefulWidget {
  const EscalationQueuePanel({
    super.key,
    this.service,
    this.canViewPersonalDetails = false,
  });

  final EscalationQueueService? service;
  final bool canViewPersonalDetails;

  @override
  State<EscalationQueuePanel> createState() => _EscalationQueuePanelState();
}

class _EscalationQueuePanelState extends State<EscalationQueuePanel> {
  late final EscalationQueueService _service =
      widget.service ?? EscalationQueueService();

  Future<void> _resolve(StaffEscalationCase c) async {
    final result = await _service.resolve(
      caseId: c.id,
      note: 'Resolved in Admin Safety',
    );
    if (!mounted) return;
    TopNoticeMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.ok ? 'Case closed' : (result.message ?? 'Failed'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppSectionCard(
      title: 'HITL & AI escalations',
      child: StreamBuilder<List<StaffEscalationCase>>(
        stream: _service.watchOpenNonMember(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Text('Could not load escalations: ${snapshot.error}');
          }
          if (!snapshot.hasData) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          final items = snapshot.data!;
          if (items.isEmpty) {
            return Text(
              'No open HITL / AI cases',
              style: theme.textTheme.bodyMedium,
            );
          }
          return Column(
            children: [
              for (final c in items)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  isThreeLine: true,
                  title: Text('${c.kind} · ${c.reason}'),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (c.userId.isNotEmpty)
                        AdminMemberLabel(
                          userId: c.userId,
                          canViewPersonalDetails:
                              widget.canViewPersonalDetails,
                        ),
                      Text(c.snippet),
                      if (c.createdAt != null)
                        Text(c.createdAt!.toIso8601String()),
                    ],
                  ),
                  trailing: TextButton(
                    onPressed: () => _resolve(c),
                    child: const Text('Resolve'),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
