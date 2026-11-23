import 'package:flutter/material.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/features/admin/customer_profile_screen.dart';
import 'package:gudgide/services/feedback_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// Staff feedback inbox with status filter and mark-reviewed actions.
class FeedbackInboxPanel extends StatefulWidget {
  const FeedbackInboxPanel({
    super.key,
    required this.session,
    this.feedbackService,
    this.canViewPersonalDetails = false,
  });

  final SessionState session;
  final FeedbackService? feedbackService;

  /// When false, ticket rows show ops-safe briefing only (App Store privacy).
  final bool canViewPersonalDetails;

  @override
  State<FeedbackInboxPanel> createState() => _FeedbackInboxPanelState();
}

class _FeedbackInboxPanelState extends State<FeedbackInboxPanel> {
  late final FeedbackService _feedback =
      widget.feedbackService ?? FeedbackService();
  String _filter = 'open';

  Future<void> _mark(StaffFeedbackEntry entry, String status) async {
    final result =
        await _feedback.markStatus(feedbackId: entry.id, status: status);
    if (!mounted) return;
    TopNoticeMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.ok
              ? 'Marked ${status.replaceAll('_', ' ')}'
              : (result.message ?? 'Could not update'),
        ),
      ),
    );
  }

  void _openCustomer(StaffFeedbackEntry entry) {
    final id = entry.userId.trim();
    if (id.isEmpty) return;
    CustomerProfileScreen.open(
      context,
      uid: id,
      canViewPersonalDetails: widget.canViewPersonalDetails,
      auditReason: 'Opened from feedback ${entry.id} · ${entry.menu}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final canPii = widget.canViewPersonalDetails;
    return AppSectionCard(
      title: 'Feedback inbox',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            canPii
                ? 'Live inbox · also emailed to team@gudgide.com'
                : 'Live inbox · ops-safe member briefing (contact PII hidden). '
                    'Also emailed to team@gudgide.com',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final f in const ['open', 'reviewed', 'closed', 'all'])
                FilterChip(
                  label: Text(f),
                  selected: _filter == f,
                  onSelected: (_) => setState(() => _filter = f),
                ),
            ],
          ),
          const SizedBox(height: 8),
          StreamBuilder<List<StaffFeedbackEntry>>(
            stream: _feedback.watchInbox(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Text('Could not load inbox: ${snapshot.error}');
              }
              if (!snapshot.hasData) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              var items = snapshot.data!;
              if (_filter != 'all') {
                items = items.where((e) => e.status == _filter).toList();
              }
              if (items.isEmpty) {
                if (widget.session.feedback.isEmpty) {
                  return const Text('No feedback yet');
                }
                return Column(
                  children: widget.session.feedback
                      .map(
                        (f) => ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text('${f.menu} · ${f.category} · ${f.kind}'),
                          subtitle: Text(f.note),
                        ),
                      )
                      .toList(),
                );
              }
              return Column(
                children: [
                  for (final f in items)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      isThreeLine: true,
                      title: Text(
                        '${f.menu} · ${f.categoryLabel} · '
                        '${f.kind.replaceAll('_', ' ')} · ${f.status}',
                      ),
                      subtitle: Text(
                        [
                          f.briefingFor(canViewPersonalDetails: canPii),
                          f.note,
                          if (f.createdAt != null)
                            f.createdAt!.toIso8601String(),
                        ].where((s) => s.trim().isNotEmpty).join('\n'),
                      ),
                      trailing: Wrap(
                        spacing: 4,
                        children: [
                          if (f.userId.trim().isNotEmpty)
                            TextButton(
                              onPressed: () => _openCustomer(f),
                              child: const Text('Open customer'),
                            ),
                          PopupMenuButton<String>(
                            onSelected: (v) => _mark(f, v),
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                value: 'reviewed',
                                child: Text('Mark reviewed'),
                              ),
                              PopupMenuItem(
                                value: 'closed',
                                child: Text('Mark closed'),
                              ),
                              PopupMenuItem(
                                value: 'open',
                                child: Text('Reopen'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
