import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/customer_privacy.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/profile_change_policy.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/admin/admin_focus.dart';
import 'package:gudgide/features/admin/customer_profile_screen.dart';
import 'package:gudgide/features/admin/knowledge_hub_chrome.dart';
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
    this.session,
  });

  final EscalationQueueService? service;
  final bool canViewPersonalDetails;
  final SessionState? session;

  @override
  State<EscalationQueuePanel> createState() => _EscalationQueuePanelState();
}

class _EscalationQueuePanelState extends State<EscalationQueuePanel> {
  late final EscalationQueueService _service =
      widget.service ?? EscalationQueueService();
  final _focusGate = AdminItemOpenGate();

  @override
  void initState() {
    super.initState();
    AdminItemFocus.pending.addListener(_onItemFocus);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onItemFocus());
  }

  @override
  void dispose() {
    AdminItemFocus.pending.removeListener(_onItemFocus);
    super.dispose();
  }

  void _onItemFocus() {
    _focusGate.accept(AdminItemKind.escalation);
    if (_focusGate.pendingId != null) setState(() {});
  }

  Future<void> _resolve(StaffEscalationCase c, {String replyText = ''}) async {
    final reply = replyText.trim();
    final result = await _service.resolve(
      caseId: c.id,
      note: reply.isEmpty ? 'Resolved in Admin Safety' : reply,
      replyText: reply,
    );
    if (!mounted) return;
    TopNoticeMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.ok
              ? (reply.isEmpty
                  ? 'Case closed'
                  : 'Reply sent to member · case closed')
              : (result.message ?? 'Failed'),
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
      session: widget.session,
    );
  }

  Future<void> _openDetail(StaffEscalationCase c) async {
    final canPii = widget.canViewPersonalDetails;
    final replyController = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: false,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        final briefing = CustomerTicketSummary.fromUserMap(
          c.user,
          canViewPersonalDetails: canPii,
          uid: c.userId,
        );
        final bottomInset = MediaQuery.viewInsetsOf(ctx).bottom;
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + bottomInset),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '${c.kind} · ${c.reason}',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (c.userId.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    AdminMemberLabel(
                      userId: c.userId,
                      canViewPersonalDetails: canPii,
                      auditReason:
                          'Opened from HITL escalation ${c.id}: ${c.reason}',
                    ),
                  ],
                  if (briefing.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(briefing, style: GudGideChromeText.description(ctx)),
                  ],
                  const SizedBox(height: 12),
                  Text(c.snippet),
                  if (c.createdAt != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      ProfileChangePolicy.formatDate(c.createdAt!),
                      style: theme.textTheme.labelMedium,
                    ),
                  ],
                  if (c.userId.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      'Reply to member',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Sent to their Private AI with a notification. '
                      'Leave blank to close without a member-facing reply.',
                      style: GudGideChromeText.description(ctx),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: replyController,
                      minLines: 3,
                      maxLines: 6,
                      maxLength: 4000,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        hintText: 'Write the reply the member will see…',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (c.userId.isNotEmpty)
                        FilledButton.tonal(
                          onPressed: () {
                            Navigator.pop(ctx);
                            _openCustomer(c);
                          },
                          child: const Text('Open customer'),
                        ),
                      FilledButton(
                        onPressed: () async {
                          final reply = replyController.text.trim();
                          Navigator.pop(ctx);
                          await _resolve(c, replyText: reply);
                        },
                        child: Text(
                          c.userId.isEmpty
                              ? 'Resolve'
                              : 'Send reply & resolve',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    replyController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<StaffEscalationCase>>(
      stream: _service.watchOpenNonMember(),
      builder: (context, snapshot) {
        final items = snapshot.data ?? const <StaffEscalationCase>[];
        final urgent = items.isNotEmpty;
        _focusGate.tryOpen<StaffEscalationCase>(
          items: items,
          idOf: (c) => c.id,
          open: _openDetail,
          mounted: () => mounted,
        );

        return ListView(
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            KnowledgeFocusCard(
              title: urgent
                  ? 'Priority: HITL escalations'
                  : 'HITL queue is clear',
              detail: urgent
                  ? '${items.length} open AI / knowledge case${items.length == 1 ? '' : 's'} needing a human close.'
                  : 'Personalised advice freezes and knowledge conflicts land here.',
              progress: urgent ? 0.2 : 1.0,
              progressLabel: '${items.length} open',
              urgent: urgent,
            ),
            const SizedBox(height: KnowledgeHubChrome.sectionGap),
            LayoutBuilder(
              builder: (context, constraints) {
                return KnowledgeKpiTile(
                  width: constraints.maxWidth,
                  icon: GudgideIcon.supportAgent,
                  label: 'Open cases',
                  value: '${items.length}',
                  detail: 'HITL · AI · knowledge',
                  accent: urgent
                      ? Theme.of(context).colorScheme.error
                      : GudGideColors.success,
                  onTap: () {},
                );
              },
            ),
            const SizedBox(height: KnowledgeHubChrome.sectionGap),
            if (snapshot.hasError)
              AppSectionCard(
                title: 'Could not load',
                child: Text('${snapshot.error}'),
              )
            else if (!snapshot.hasData)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (items.isEmpty)
              const AppSectionCard(
                title: 'Nothing open',
                child: Text('No open HITL / AI cases.'),
              )
            else
              for (final c in items)
                KnowledgeItemCard(
                  title: '${c.kind} · ${c.reason}',
                  subtitle: [
                    if (c.snippet.trim().isNotEmpty)
                      c.snippet.length > 100
                          ? '${c.snippet.substring(0, 100).trim()}…'
                          : c.snippet,
                    if (c.createdAt != null)
                      ProfileChangePolicy.formatDate(c.createdAt!),
                  ].join(' · '),
                  statusLabel: 'Open',
                  statusKind: KnowledgeStatusKind.urgent,
                  openLabel: 'Review',
                  onOpen: () => _openDetail(c),
                ),
          ],
        );
      },
    );
  }
}
