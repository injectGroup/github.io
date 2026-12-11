import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/profile_change_policy.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/admin/admin_focus.dart';
import 'package:gudgide/features/admin/customer_profile_screen.dart';
import 'package:gudgide/features/admin/knowledge_hub_chrome.dart';
import 'package:gudgide/services/feedback_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// Staff feedback inbox with hub chrome, filters, and mark-reviewed actions.
class FeedbackInboxPanel extends StatefulWidget {
  const FeedbackInboxPanel({
    super.key,
    required this.session,
    this.feedbackService,
    this.canViewPersonalDetails = false,
  });

  final SessionState session;
  final FeedbackService? feedbackService;
  final bool canViewPersonalDetails;

  @override
  State<FeedbackInboxPanel> createState() => _FeedbackInboxPanelState();
}

class _FeedbackInboxPanelState extends State<FeedbackInboxPanel> {
  late final FeedbackService _feedback =
      widget.feedbackService ?? FeedbackService();
  final _focusGate = AdminItemOpenGate();
  String _filter = 'open';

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
    _focusGate.accept(AdminItemKind.feedback);
    if (_focusGate.pendingId != null && _filter != 'all') {
      setState(() => _filter = 'all');
    } else if (_focusGate.pendingId != null) {
      setState(() {});
    }
  }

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

  KnowledgeStatusKind _kind(String status) => switch (status) {
        'open' => KnowledgeStatusKind.urgent,
        'reviewed' => KnowledgeStatusKind.inProgress,
        'closed' => KnowledgeStatusKind.completed,
        _ => KnowledgeStatusKind.todo,
      };

  Future<void> _openDetail(StaffFeedbackEntry f) async {
    final canPii = widget.canViewPersonalDetails;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: false,
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          '${f.menu} · ${f.categoryLabel}',
                          style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ),
                      KnowledgeStatusTag(
                        label: f.status,
                        kind: _kind(f.status),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    f.briefingFor(canViewPersonalDetails: canPii),
                    style: GudGideChromeText.description(ctx),
                  ),
                  const SizedBox(height: 12),
                  Text(f.note),
                  if (f.createdAt != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      ProfileChangePolicy.formatDate(f.createdAt!),
                      style: Theme.of(ctx).textTheme.labelMedium,
                    ),
                  ],
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (f.userId.trim().isNotEmpty)
                        FilledButton.tonal(
                          onPressed: () {
                            Navigator.pop(ctx);
                            _openCustomer(f);
                          },
                          child: const Text('Open customer'),
                        ),
                      FilledButton(
                        onPressed: () async {
                          Navigator.pop(ctx);
                          await _mark(f, 'reviewed');
                        },
                        child: const Text('Mark reviewed'),
                      ),
                      OutlinedButton(
                        onPressed: () async {
                          Navigator.pop(ctx);
                          await _mark(f, 'closed');
                        },
                        child: const Text('Close'),
                      ),
                      TextButton(
                        onPressed: () async {
                          Navigator.pop(ctx);
                          await _mark(f, 'open');
                        },
                        child: const Text('Reopen'),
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
  }

  @override
  Widget build(BuildContext context) {
    final canPii = widget.canViewPersonalDetails;

    return StreamBuilder<List<StaffFeedbackEntry>>(
      stream: _feedback.watchInbox(),
      builder: (context, snapshot) {
        final all = snapshot.data ?? const <StaffFeedbackEntry>[];
        final open = all.where((e) => e.status == 'open').length;
        final reviewed = all.where((e) => e.status == 'reviewed').length;
        final closed = all.where((e) => e.status == 'closed').length;
        var items = all;
        if (_filter != 'all') {
          items = all.where((e) => e.status == _filter).toList();
        }
        final urgent = open > 0;
        _focusGate.tryOpen<StaffFeedbackEntry>(
          items: all,
          idOf: (e) => e.id,
          open: _openDetail,
          mounted: () => mounted,
        );

        return ListView(
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            KnowledgeFocusCard(
              title: urgent
                  ? 'Priority: member feedback'
                  : 'Feedback inbox is quiet',
              detail: canPii
                  ? 'Live inbox · also emailed to team@gudgide.com'
                  : 'Ops-safe briefing (contact PII hidden). Also emailed to team@gudgide.com',
              progress: all.isEmpty
                  ? 1.0
                  : ((reviewed + closed) / all.length).clamp(0.08, 1.0),
              progressLabel: '$open open · $reviewed reviewed · $closed closed',
              urgent: urgent,
              onTap: () => setState(() => _filter = 'open'),
            ),
            const SizedBox(height: KnowledgeHubChrome.sectionGap),
            LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 560;
                final tileW = wide
                    ? (constraints.maxWidth - KnowledgeHubChrome.tileGap * 2) /
                        3
                    : (constraints.maxWidth - KnowledgeHubChrome.tileGap) / 2;
                return Wrap(
                  spacing: KnowledgeHubChrome.tileGap,
                  runSpacing: KnowledgeHubChrome.tileGap,
                  children: [
                    KnowledgeKpiTile(
                      width: tileW,
                      icon: GudgideIcon.feedback,
                      label: 'Open',
                      value: '$open',
                      detail: 'Needs review',
                      accent: urgent
                          ? Theme.of(context).colorScheme.error
                          : GudGideColors.success,
                      onTap: () => setState(() => _filter = 'open'),
                    ),
                    KnowledgeKpiTile(
                      width: tileW,
                      icon: GudgideIcon.verified,
                      label: 'Reviewed',
                      value: '$reviewed',
                      detail: 'In progress',
                      accent: GudGideColors.primary,
                      onTap: () => setState(() => _filter = 'reviewed'),
                    ),
                    KnowledgeKpiTile(
                      width: tileW,
                      icon: GudgideIcon.checkCircle,
                      label: 'Closed',
                      value: '$closed',
                      detail: 'Done',
                      accent: GudGideColors.success,
                      onTap: () => setState(() => _filter = 'closed'),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: KnowledgeHubChrome.sectionGap),
            KnowledgeFilterBar(
              labels: [
                'Open ($open)',
                'Reviewed ($reviewed)',
                'Closed ($closed)',
                'All (${all.length})',
              ],
              selectedIndex: const ['open', 'reviewed', 'closed', 'all']
                  .indexOf(_filter)
                  .clamp(0, 3),
              onSelected: (i) => setState(
                () => _filter =
                    const ['open', 'reviewed', 'closed', 'all'][i],
              ),
            ),
            const SizedBox(height: 14),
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
            else if (items.isEmpty && widget.session.feedback.isEmpty)
              const AppSectionCard(
                title: 'Nothing here',
                child: Text('No feedback yet.'),
              )
            else if (items.isEmpty)
              const AppSectionCard(
                title: 'Nothing in this filter',
                child: Text('Try Open or All.'),
              )
            else
              for (final f in items)
                KnowledgeItemCard(
                  title: '${f.menu} · ${f.categoryLabel}',
                  subtitle: [
                    f.kind.replaceAll('_', ' '),
                    f.briefingFor(canViewPersonalDetails: canPii),
                    if (f.note.trim().isNotEmpty)
                      f.note.length > 80
                          ? '${f.note.substring(0, 80).trim()}…'
                          : f.note,
                  ].where((s) => s.trim().isNotEmpty).join(' · '),
                  statusLabel: f.status,
                  statusKind: _kind(f.status),
                  leadingComplete: f.status == 'closed',
                  openLabel: 'Open',
                  onOpen: () => _openDetail(f),
                ),
          ],
        );
      },
    );
  }
}
