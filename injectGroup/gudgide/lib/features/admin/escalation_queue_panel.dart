import 'package:flutter/material.dart';
import 'package:gudgide/core/customer_privacy.dart';
import 'package:gudgide/features/admin/customer_profile_screen.dart';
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

  void _openCustomer(StaffEscalationCase c) {
    final id = c.userId.trim();
    if (id.isEmpty) return;
    CustomerProfileScreen.open(
      context,
      uid: id,
      canViewPersonalDetails: widget.canViewPersonalDetails,
      auditReason: 'Opened from HITL escalation ${c.id}: ${c.reason}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final canPii = widget.canViewPersonalDetails;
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
                          canViewPersonalDetails: canPii,
                          auditReason:
                              'Opened from HITL escalation ${c.id}: ${c.reason}',
                        ),
                      Builder(
                        builder: (_) {
                          final briefing = CustomerTicketSummary.fromUserMap(
                            c.user,
                            canViewPersonalDetails: canPii,
                            uid: c.userId,
                          );
                          if (briefing.isEmpty) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 2, bottom: 2),
                            child: Text(
                              briefing,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          );
                        },
                      ),
                      Text(c.snippet),
                      if (c.createdAt != null)
                        Text(c.createdAt!.toIso8601String()),
                    ],
                  ),
                  trailing: Wrap(
                    spacing: 4,
                    children: [
                      if (c.userId.isNotEmpty)
                        TextButton(
                          onPressed: () => _openCustomer(c),
                          child: const Text('Open customer'),
                        ),
                      TextButton(
                        onPressed: () => _resolve(c),
                        child: const Text('Resolve'),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
