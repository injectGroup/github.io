import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/admin/knowledge_hub_chrome.dart';
import 'package:gudgide/services/journey_rd_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/top_notice.dart';

const _phaseStatuses = <String>[
  'todo',
  'in_progress',
  'validating',
  'done',
  'killed',
  'deferred',
];

const _riskStatuses = <String>[
  'open',
  'validating',
  'passed',
  'failed',
  'mitigated',
  'deferred',
];

/// Admin Insights → Journey R&D — JRN-001 §3.5 phased roadmap + gated metrics.
class JourneyRdPanel extends StatefulWidget {
  const JourneyRdPanel({super.key, this.service});

  final JourneyRdService? service;

  @override
  State<JourneyRdPanel> createState() => _JourneyRdPanelState();
}

class _JourneyRdPanelState extends State<JourneyRdPanel> {
  late final JourneyRdService _service =
      widget.service ?? JourneyRdService();
  bool _refreshing = false;
  bool _seeding = false;
  String? _busyItemId;

  Future<void> _ensureBoard() async {
    if (_seeding) return;
    setState(() => _seeding = true);
    try {
      await _service.ensureAndRead();
    } catch (_) {
      // Stream may still pick up a later seed from schedule/refresh.
    } finally {
      if (mounted) setState(() => _seeding = false);
    }
  }

  Future<void> _refreshMetrics() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    final result = await _service.refreshMetrics();
    if (!mounted) return;
    setState(() => _refreshing = false);
    TopNoticeMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.message ?? (result.ok ? 'Done' : 'Failed'))),
    );
  }

  Future<void> _editItem({
    required String kind,
    required String id,
    required String title,
    required String status,
    required String staffNote,
    required List<String> allowedStatuses,
  }) async {
    final noteCtrl = TextEditingController(text: staffNote);
    var nextStatus = status;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: false,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setLocal) {
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  4,
                  20,
                  20 + MediaQuery.viewInsetsOf(ctx).bottom,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      title,
                      style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 12),
                    DropdownMenu<String>(
                      initialSelection: allowedStatuses.contains(nextStatus)
                          ? nextStatus
                          : allowedStatuses.first,
                      label: const Text('Follow-up status'),
                      dropdownMenuEntries: [
                        for (final s in allowedStatuses)
                          DropdownMenuEntry(value: s, label: s),
                      ],
                      onSelected: (v) {
                        if (v == null) return;
                        setLocal(() => nextStatus = v);
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: noteCtrl,
                      minLines: 2,
                      maxLines: 5,
                      decoration: const InputDecoration(
                        labelText: 'Staff note',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Save'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    if (saved != true || !mounted) {
      noteCtrl.dispose();
      return;
    }
    setState(() => _busyItemId = id);
    final result = await _service.updateItem(
      kind: kind,
      id: id,
      status: nextStatus,
      staffNote: noteCtrl.text.trim(),
    );
    noteCtrl.dispose();
    if (!mounted) return;
    setState(() => _busyItemId = null);
    TopNoticeMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.message ?? (result.ok ? 'Saved' : 'Failed'))),
    );
  }

  KnowledgeStatusKind _phaseKind(String status) => switch (status) {
        'done' || 'passed' || 'mitigated' => KnowledgeStatusKind.completed,
        'in_progress' || 'validating' => KnowledgeStatusKind.inProgress,
        'killed' || 'failed' => KnowledgeStatusKind.urgent,
        'deferred' => KnowledgeStatusKind.todo,
        _ => KnowledgeStatusKind.todo,
      };

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<JourneyRdBoardSnapshot?>(
      stream: _service.watchBoard(),
      builder: (context, snapshot) {
        final board = snapshot.data;
        if (board == null &&
            !_seeding &&
            snapshot.connectionState == ConnectionState.active) {
          WidgetsBinding.instance.addPostFrameCallback((_) => _ensureBoard());
        }

        if (board == null) {
          return ListView(
            padding: const EdgeInsets.only(bottom: 28),
            children: [
              KnowledgeFocusCard(
                title: 'Seeding Journey R&D board',
                detail:
                    'First open creates the JRN-001 phased roadmap. You can also tap Refresh metrics.',
                progress: 0.12,
                progressLabel: _seeding ? 'Seeding…' : 'Waiting for board',
              ),
              const SizedBox(height: KnowledgeHubChrome.sectionGap),
              AppSectionCard(
                title: 'Actions',
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: _seeding ? null : _ensureBoard,
                      icon: const Icon(Icons.playlist_add_check),
                      label: Text(_seeding ? 'Seeding…' : 'Seed board'),
                    ),
                    FilledButton.icon(
                      onPressed: _refreshing ? null : _refreshMetrics,
                      icon: _refreshing
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.refresh),
                      label: const Text('Refresh metrics'),
                    ),
                  ],
                ),
              ),
            ],
          );
        }

        final m = board.metrics;
        final gated = !m.gatheringActive || m.metricsSuppressed;
        final focusTitle = gated
            ? 'Gathering paused — ${m.remainingToThreshold} more Journey members'
            : 'Journey R&D metrics live';
        final focusDetail = gated
            ? (m.suppressReason ??
                'Funnel metrics start at ${board.minUniqueUsers} unique Journey members (same north-star as Build Solution).')
            : 'Binge-wait cohort ${m.bingeWaitCount ?? 0} · arrived ${m.withArrivedAt} · revisions ${m.needsRevisionApprox ?? '—'}';

        return ListView(
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            KnowledgeFocusCard(
              title: focusTitle,
              detail: focusDetail,
              progress: m.thresholdProgress.clamp(0.0, 1.0),
              progressLabel:
                  '${m.uniqueJourneyUsers} / ${board.minUniqueUsers} unique Journey members',
              urgent: !gated && (m.bingeWaitShare ?? 0) >= 0.25,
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
                      icon: GudgideIcon.groups,
                      label: 'Cohort',
                      value: '${m.uniqueJourneyUsers}',
                      detail: gated ? 'Below threshold' : 'Gathering on',
                      accent: GudGideColors.primary,
                      onTap: () {},
                    ),
                    KnowledgeKpiTile(
                      width: tileW,
                      icon: GudgideIcon.route,
                      label: 'Binge-wait',
                      value: gated ? '—' : '${m.bingeWaitCount ?? 0}',
                      detail: gated
                          ? 'Hidden until ${board.minUniqueUsers}'
                          : '${((m.bingeWaitShare ?? 0) * 100).toStringAsFixed(0)}% of cohort',
                      accent: GudGideColors.goldBright,
                      onTap: () {},
                    ),
                    KnowledgeKpiTile(
                      width: tileW,
                      icon: GudgideIcon.flightTakeoff,
                      label: 'Arrived',
                      value: gated ? '—' : '${m.withArrivedAt}',
                      detail: 'arrivedAt set',
                      accent: GudGideColors.success,
                      onTap: () {},
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: KnowledgeHubChrome.sectionGap),
            AppSectionCard(
              title: 'Actions',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '${board.documentId} · ${board.title}',
                    style: GudGideChromeText.description(context),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: _refreshing ? null : _refreshMetrics,
                        icon: _refreshing
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.refresh),
                        label: const Text('Refresh metrics'),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: _seeding ? null : _ensureBoard,
                        icon: const Icon(Icons.sync),
                        label: const Text('Resync blueprint'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (!gated && m.stageActiveMix.isNotEmpty) ...[
              const SizedBox(height: KnowledgeHubChrome.sectionGap),
              AppSectionCard(
                title: 'Active stage mix',
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final e in (m.stageActiveMix.entries.toList()
                      ..sort((a, b) => a.key.compareTo(b.key))))
                      Chip(label: Text('${e.key}: ${e.value}')),
                  ],
                ),
              ),
            ],
            const SizedBox(height: KnowledgeHubChrome.sectionGap),
            Text(
              'Phases',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 8),
            for (final p in board.phases)
              KnowledgeItemCard(
                title: 'Phase ${p.number} · ${p.title}',
                subtitle:
                    '${p.windowWeeks} weeks · ${p.goal.length > 120 ? '${p.goal.substring(0, 120).trim()}…' : p.goal}',
                statusLabel: p.status,
                statusKind: _phaseKind(p.status),
                leadingComplete: p.status == 'done',
                openLabel: _busyItemId == p.id ? 'Saving…' : 'Update',
                onOpen: () {
                  if (_busyItemId == p.id) return;
                  _editItem(
                    kind: 'phase',
                    id: p.id,
                    title: 'Phase ${p.number} · ${p.title}',
                    status: p.status,
                    staffNote: p.staffNote,
                    allowedStatuses: _phaseStatuses,
                  );
                },
              ),
            const SizedBox(height: KnowledgeHubChrome.sectionGap),
            Text(
              'Risks to validate first',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 8),
            for (final r in board.risks)
              KnowledgeItemCard(
                title: r.title,
                subtitle: r.whyExistential.length > 140
                    ? '${r.whyExistential.substring(0, 140).trim()}…'
                    : r.whyExistential,
                statusLabel: r.status,
                statusKind: _phaseKind(r.status),
                leadingComplete:
                    r.status == 'passed' || r.status == 'mitigated',
                openLabel: _busyItemId == r.id ? 'Saving…' : 'Update',
                onOpen: () {
                  if (_busyItemId == r.id) return;
                  _editItem(
                    kind: 'risk',
                    id: r.id,
                    title: r.title,
                    status: r.status,
                    staffNote: r.staffNote,
                    allowedStatuses: _riskStatuses,
                  );
                },
              ),
            const SizedBox(height: KnowledgeHubChrome.sectionGap),
            AppSectionCard(
              title: 'What this section is not',
              child: Text(
                'This board tracks R&D status and gated funnel metrics. Member '
                'Between Stages, stageProgress, Functions Verified, journey_funnel, '
                'revision/proof tiers, and lifetime medal moments ship on the live '
                'Journey stack — not as a Riverpod rewrite. Insights → Journey remains '
                'the anonymised insight feed.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ],
        );
      },
    );
  }
}
