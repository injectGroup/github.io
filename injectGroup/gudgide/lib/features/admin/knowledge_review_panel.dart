import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/admin/admin_focus.dart';
import 'package:gudgide/features/admin/knowledge_hub_chrome.dart';
import 'package:gudgide/services/admin_notification_service.dart';
import 'package:gudgide/services/knowledge_review_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/app_sheet_header.dart';
import 'package:gudgide/widgets/app_tall_sheet.dart';
import 'package:gudgide/widgets/top_notice.dart';
import 'package:url_launcher/url_launcher.dart';

enum _ReviewFilter { all, newPending, deferred }

/// Admin: Tier 1 corpus changes — Approve or Leave for now (Knowledge Hub chrome).
class KnowledgeReviewPanel extends StatefulWidget {
  const KnowledgeReviewPanel({
    super.key,
    this.service,
    this.adminNotifications,
  });

  final KnowledgeReviewService? service;
  final AdminNotificationService? adminNotifications;

  @override
  State<KnowledgeReviewPanel> createState() => _KnowledgeReviewPanelState();
}

class _KnowledgeReviewPanelState extends State<KnowledgeReviewPanel> {
  late final KnowledgeReviewService _service =
      widget.service ?? KnowledgeReviewService();
  late final AdminNotificationService _adminNotifications =
      widget.adminNotifications ?? AdminNotificationService();
  final Set<String> _busyIds = <String>{};
  final _focusGate = AdminItemOpenGate();
  _ReviewFilter _filter = _ReviewFilter.all;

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
    _focusGate.accept(AdminItemKind.knowledgeDoc);
    if (_focusGate.pendingId != null && _filter != _ReviewFilter.all) {
      setState(() => _filter = _ReviewFilter.all);
    } else if (_focusGate.pendingId != null) {
      setState(() {});
    }
  }

  Future<void> _runAction(
    PendingKnowledgeReview item, {
    required bool approve,
  }) async {
    if (_busyIds.contains(item.id)) return;
    setState(() => _busyIds.add(item.id));
    final result = approve
        ? await _service.approve(documentId: item.id)
        : await _service.leaveForNow(documentId: item.id);
    if (!mounted) return;
    setState(() => _busyIds.remove(item.id));
    TopNoticeMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.message ?? (result.ok ? 'Done' : 'Failed'))),
    );
  }

  Future<void> _openSource(String? url) async {
    if (url == null || url.isEmpty) return;
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _openDetail(PendingKnowledgeReview item) async {
    final busy = _busyIds.contains(item.id);
    // Why: Alerts stay unread until inbox tap — opening Review from this
    // filter must clear the matching Admin alert for the same guidance page.
    unawaited(
      _adminNotifications.markReadForKnowledgeReview(
        documentId: item.id,
        title: item.title,
      ),
    );
    // Why: drag-handle alone fails often on phone/web with a scrolling body;
    // AppSheetHeader gives an explicit Back/Close without Approve / Leave.
    await showAppTallSheet<void>(
      context: context,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppSheetHeader(
              title: 'Knowledge review',
              subtitle: item.wasDeferred ? 'Deferred' : 'Pending approval',
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        KnowledgeStatusTag(
                          label: item.wasDeferred ? 'Deferred' : 'Pending',
                          kind: item.wasDeferred
                              ? KnowledgeStatusKind.inProgress
                              : KnowledgeStatusKind.urgent,
                        ),
                      ],
                    ),
                    if (item.wasDeferred) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Left for now — still using the last approved version.',
                        style: GudGideChromeText.description(ctx),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Text(item.plainEnglish, style: theme.textTheme.bodyLarge),
                    const SizedBox(height: 12),
                    Text(
                      'What changed',
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(item.changeSummary),
                    if (item.sourceUrl != null) ...[
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          onPressed: () => _openSource(item.sourceUrl),
                          child: const Text('Open official page'),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton(
                            onPressed: busy
                                ? null
                                : () async {
                                    Navigator.pop(ctx);
                                    await _runAction(item, approve: true);
                                  },
                            child: Text(busy ? 'Working…' : 'Approve'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: busy
                                ? null
                                : () async {
                                    Navigator.pop(ctx);
                                    await _runAction(item, approve: false);
                                  },
                            child: const Text('Leave for now'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<PendingKnowledgeReview>>(
      stream: _service.watchPendingReviews(),
      builder: (context, snapshot) {
        final items = snapshot.data ?? const <PendingKnowledgeReview>[];
        final deferred = items.where((i) => i.wasDeferred).length;
        final fresh = items.length - deferred;
        final visible = items.where((i) {
          return switch (_filter) {
            _ReviewFilter.all => true,
            _ReviewFilter.newPending => !i.wasDeferred,
            _ReviewFilter.deferred => i.wasDeferred,
          };
        }).toList(growable: false);
        final urgent = items.isNotEmpty;
        _focusGate.tryOpen<PendingKnowledgeReview>(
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
                  ? 'Priority: corpus reviews'
                  : 'Knowledge reviews are clear',
              detail: urgent
                  ? '${items.length} guidance page${items.length == 1 ? '' : 's'} waiting. '
                      'Approve updates advice in the app; Leave for now keeps the last approved version.'
                  : 'When an official guidance page changes, it lands here for HITL.',
              progress: urgent ? 0.25 : 1.0,
              progressLabel: urgent
                  ? '$fresh new · $deferred deferred'
                  : 'No pending Tier 1 reviews',
              urgent: urgent,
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
                      label: 'Waiting',
                      value: '${items.length}',
                      detail: 'Total pending',
                      accent: urgent
                          ? Theme.of(context).colorScheme.error
                          : GudGideColors.success,
                      onTap: () =>
                          setState(() => _filter = _ReviewFilter.all),
                    ),
                    KnowledgeKpiTile(
                      width: tileW,
                      icon: GudgideIcon.warning,
                      label: 'New',
                      value: '$fresh',
                      detail: 'Not deferred',
                      accent: GudGideColors.goldBright,
                      onTap: () =>
                          setState(() => _filter = _ReviewFilter.newPending),
                    ),
                    KnowledgeKpiTile(
                      width: tileW,
                      icon: GudgideIcon.calendarDay,
                      label: 'Deferred',
                      value: '$deferred',
                      detail: 'Left for now',
                      accent: GudGideColors.primary,
                      onTap: () =>
                          setState(() => _filter = _ReviewFilter.deferred),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: KnowledgeHubChrome.sectionGap),
            KnowledgeFilterBar(
              labels: [
                'All (${items.length})',
                'New ($fresh)',
                'Deferred ($deferred)',
              ],
              selectedIndex: _ReviewFilter.values.indexOf(_filter),
              onSelected: (i) =>
                  setState(() => _filter = _ReviewFilter.values[i]),
            ),
            const SizedBox(height: 14),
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
            else if (visible.isEmpty)
              const AppSectionCard(
                title: 'Nothing waiting',
                child: Text('No guidance pages in this filter.'),
              )
            else
              for (final item in visible)
                KnowledgeItemCard(
                  title: item.title,
                  subtitle: item.wasDeferred
                      ? 'Deferred · ${item.changeSummary}'
                      : item.changeSummary,
                  statusLabel: item.wasDeferred ? 'Deferred' : 'Pending',
                  statusKind: item.wasDeferred
                      ? KnowledgeStatusKind.inProgress
                      : KnowledgeStatusKind.urgent,
                  openLabel: 'Review',
                  onOpen: () => _openDetail(item),
                ),
          ],
        );
      },
    );
  }
}
