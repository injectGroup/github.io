import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/admin/admin_focus.dart';
import 'package:gudgide/features/admin/knowledge_hub_chrome.dart';
import 'package:gudgide/services/member_report_review_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// Admin: member reports on chat messages — hub chrome.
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
    _focusGate.accept(AdminItemKind.report);
    if (_focusGate.pendingId != null) setState(() {});
  }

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
              : 'AI suggested hiding: $reason';
        }
        return 'AI kept visible: $reason';
      case 'failed':
        return 'AI review did not finish — decide manually.';
      case 'skipped':
        return 'AI did not review this report.';
      default:
        return 'AI review in progress…';
    }
  }

  Future<void> _openDetail(MemberReportCase item) async {
    final busy = _busyIds.contains(item.id);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: false,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    item.ruleLabel,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Room: ${item.roomId}',
                    style: GudGideChromeText.description(ctx),
                  ),
                  const SizedBox(height: 12),
                  Text(item.messageText, style: theme.textTheme.bodyLarge),
                  if (item.reporterNote.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text('Reporter note: ${item.reporterNote}'),
                  ],
                  const SizedBox(height: 12),
                  Text(
                    _aiLine(item),
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          onPressed: busy
                              ? null
                              : () async {
                                  Navigator.pop(ctx);
                                  await _decide(
                                    item,
                                    MemberReportAction.show,
                                  );
                                },
                          child: Text(busy ? 'Working…' : 'Keep visible'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: busy
                              ? null
                              : () async {
                                  Navigator.pop(ctx);
                                  await _decide(
                                    item,
                                    MemberReportAction.hide,
                                  );
                                },
                          child: const Text('Hide message'),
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
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<MemberReportCase>>(
      stream: _service.watchOpenCases(),
      builder: (context, snapshot) {
        final items = snapshot.data ?? const <MemberReportCase>[];
        final urgent = items.isNotEmpty;
        _focusGate.tryOpen<MemberReportCase>(
          items: items,
          idOf: (i) => i.id,
          open: _openDetail,
          mounted: () => mounted,
        );

        return ListView(
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            KnowledgeFocusCard(
              title: urgent
                  ? 'Priority: member reports'
                  : 'Member reports are clear',
              detail:
                  'AI gives a first decision. Confirm or change it — every decision closes the report.',
              progress: urgent ? 0.2 : 1.0,
              progressLabel: '${items.length} waiting',
              urgent: urgent,
            ),
            const SizedBox(height: KnowledgeHubChrome.sectionGap),
            LayoutBuilder(
              builder: (context, constraints) {
                return KnowledgeKpiTile(
                  width: constraints.maxWidth,
                  icon: GudgideIcon.warning,
                  label: 'Open reports',
                  value: '${items.length}',
                  detail: 'Needs staff outcome',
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
            else if (!snapshot.hasData &&
                snapshot.connectionState == ConnectionState.waiting)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (items.isEmpty)
              const AppSectionCard(
                title: 'Nothing waiting',
                child: Text('No member reports waiting for review.'),
              )
            else
              for (final item in items)
                KnowledgeItemCard(
                  title: item.ruleLabel,
                  subtitle: [
                    'Room ${item.roomId}',
                    _aiLine(item),
                    if (item.messageText.trim().isNotEmpty)
                      item.messageText.length > 80
                          ? '${item.messageText.substring(0, 80).trim()}…'
                          : item.messageText,
                  ].join(' · '),
                  statusLabel: 'Open',
                  statusKind: KnowledgeStatusKind.urgent,
                  openLabel: 'Review',
                  onOpen: () => _openDetail(item),
                ),
          ],
        );
      },
    );
  }
}
