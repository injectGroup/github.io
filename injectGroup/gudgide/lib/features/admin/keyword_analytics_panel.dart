import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/services/keyword_analytics.dart';
import 'package:gudgide/services/keyword_analytics_service.dart';
import 'package:gudgide/services/keyword_taxonomy.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// Admin Keyword Analytics — Build Solution tracker + safety pulse.
///
/// Live Firestore `problemClusters` when present; demo fallback when empty.
class KeywordAnalyticsPanel extends StatefulWidget {
  const KeywordAnalyticsPanel({super.key, this.snapshot, this.service});

  final KeywordAnalyticsSnapshot? snapshot;
  final KeywordAnalyticsService? service;

  @override
  State<KeywordAnalyticsPanel> createState() => _KeywordAnalyticsPanelState();
}

class _KeywordAnalyticsPanelState extends State<KeywordAnalyticsPanel> {
  late KeywordAnalyticsSnapshot _data;
  late final KeywordAnalyticsService _service =
      widget.service ?? KeywordAnalyticsService();
  String _timeframe = '30d';
  String _corridor = 'All';
  String _lifecycle = 'All';
  /// Developer loop: show only ready_to_build / in_progress / triggered.
  bool _buildQueueOnly = false;
  ProblemCluster? _inspecting;
  bool _live = false;

  @override
  void initState() {
    super.initState();
    _data = widget.snapshot ?? KeywordAnalyticsDemo.snapshot();
    if (widget.snapshot == null) {
      _service.watchSnapshot().listen((snap) {
        if (!mounted) return;
        setState(() {
          _data = snap;
          _live = true;
        });
      });
    }
  }

  Future<void> _exportCluster(ProblemCluster c) async {
    final spec = [
      'Cluster: ${c.title}',
      'Id: ${c.id}',
      'Unique users: ${c.uniqueCount}',
      'Status: ${c.status.label}',
      'Quotes:',
      ...c.sampleQuotes.map((q) => '- $q'),
    ].join('\n');
    await Clipboard.setData(ClipboardData(text: spec));
    if (!mounted) return;
    TopNoticeMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Cluster spec copied to clipboard')),
    );
  }

  Future<void> _markInProgress(ProblemCluster c) async {
    final yuzuCtrl = TextEditingController(text: c.yuzuTaskId ?? '');
    final noteCtrl = TextEditingController(text: c.roadmapNote ?? '');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Mark In Progress'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Link a Yuzu implementation card (developers close the loop). '
              'The agent never creates tickets.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: yuzuCtrl,
              decoration: const InputDecoration(
                labelText: 'Yuzu task id',
                hintText: 'task-…',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(
                labelText: 'Roadmap note',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final result = await _service.setClusterStatus(
      clusterId: c.id,
      status: 'in_progress',
      yuzuTaskId: yuzuCtrl.text,
      roadmapNote: noteCtrl.text,
    );
    if (!mounted) return;
    if (result.ok) {
      setState(() {
        final list = [..._data.clusters];
        final i = list.indexWhere((x) => x.id == c.id);
        if (i >= 0) {
          list[i] = list[i].copyWith(
            status: ClusterStatus.inProgress,
            yuzuTaskId: yuzuCtrl.text.trim().isEmpty
                ? null
                : yuzuCtrl.text.trim(),
            roadmapNote: noteCtrl.text.trim().isEmpty
                ? null
                : noteCtrl.text.trim(),
          );
          _data = KeywordAnalyticsSnapshot(
            clusters: list,
            safetyQueue: _data.safetyQueue,
            serviceGaps: _data.serviceGaps,
            activeSolutionTriggers:
                list.where((x) => x.isTriggered).length,
            communityHealthScore: _data.communityHealthScore,
            aiResolutionRate: _data.aiResolutionRate,
            safetyInterventions: _data.safetyInterventions,
            heatmap: _data.heatmap,
          );
          _inspecting = list[i];
        }
      });
    }
    TopNoticeMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.ok
              ? 'Cluster marked In Progress'
              : (result.message ?? 'Could not update cluster'),
        ),
      ),
    );
  }

  Future<void> _markShipped(ProblemCluster c) async {
    final releaseCtrl = TextEditingController(text: c.shippedRelease ?? '');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Mark Shipped'),
        content: TextField(
          controller: releaseCtrl,
          decoration: const InputDecoration(
            labelText: 'Release / build note',
            hintText: 'e.g. web 1.0.0+96',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Ship'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final result = await _service.setClusterStatus(
      clusterId: c.id,
      status: 'shipped',
      shippedRelease: releaseCtrl.text,
    );
    if (!mounted) return;
    if (result.ok) {
      setState(() {
        final list = [..._data.clusters];
        final i = list.indexWhere((x) => x.id == c.id);
        if (i >= 0) {
          list[i] = list[i].copyWith(
            status: ClusterStatus.shipped,
            shippedRelease: releaseCtrl.text.trim().isEmpty
                ? null
                : releaseCtrl.text.trim(),
          );
          _data = KeywordAnalyticsSnapshot(
            clusters: list,
            safetyQueue: _data.safetyQueue,
            serviceGaps: _data.serviceGaps,
            activeSolutionTriggers:
                list.where((x) => x.isTriggered).length,
            communityHealthScore: _data.communityHealthScore,
            aiResolutionRate: _data.aiResolutionRate,
            safetyInterventions: _data.safetyInterventions,
            heatmap: _data.heatmap,
          );
          _inspecting = list[i];
        }
      });
    }
    TopNoticeMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.ok
              ? 'Cluster marked Shipped — watch unique mentions for 30d'
              : (result.message ?? 'Could not update cluster'),
        ),
      ),
    );
  }

  Future<void> _safetyAction(SafetyQueueItem item, {required bool approve}) async {
    final result = await _service.resolveSafetyFlag(
      flagId: item.id,
      status: 'closed',
      staffNote: approve ? 'Approved in keyword pulse' : 'Delete & warn from keyword pulse',
    );
    if (!mounted) return;
    TopNoticeMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.ok
              ? (approve ? 'Flag closed' : 'Flag closed · warn recorded')
              : (result.message ?? 'Action failed'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final wide = MediaQuery.sizeOf(context).width >= 900;

    return AppSectionCard(
      title: 'Keyword analytics',
      bottomPadding: 14,
      child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Problem clusters from community chat. Build Solution fires at '
          '${KeywordTaxonomy.buildSolutionThreshold} unique users '
          '(${KeywordTaxonomy.rollingWindowDays}-day window).'
          '${_live ? ' · Live Firestore' : ' · Demo fallback when empty'}',
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _FilterChip(
              label: 'Corridor',
              value: _corridor,
              options: const ['All', 'UK', 'NG'],
              onChanged: (v) => setState(() => _corridor = v),
            ),
            _FilterChip(
              label: 'Lifecycle',
              value: _lifecycle,
              options: const [
                'All',
                'Planning',
                'Arrival',
                'Year 1',
                'Settled',
              ],
              onChanged: (v) => setState(() => _lifecycle = v),
            ),
            _FilterChip(
              label: 'Timeframe',
              value: _timeframe,
              options: const ['7d', '30d', '90d'],
              onChanged: (v) => setState(() => _timeframe = v),
            ),
            FilterChip(
              label: const Text('Build Solution queue'),
              selected: _buildQueueOnly,
              onSelected: (v) => setState(() => _buildQueueOnly = v),
            ),
          ],
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final kpiWidth = constraints.maxWidth >= 720
                ? (constraints.maxWidth - 36) / 4
                : (constraints.maxWidth - 12) / 2;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                SizedBox(
                  width: kpiWidth,
                  child: _KpiCard(
                    label: 'Active Solution Triggers',
                    value: '${_data.activeSolutionTriggers}',
                    accent: scheme.error,
                  ),
                ),
                SizedBox(
                  width: kpiWidth,
                  child: _KpiCard(
                    label: 'Community Health',
                    value:
                        '${(_data.communityHealthScore * 100).round()}%',
                    accent: scheme.tertiary,
                  ),
                ),
                SizedBox(
                  width: kpiWidth,
                  child: _KpiCard(
                    label: 'AI Resolution Rate',
                    value: _data.aiResolutionRate == null
                        ? '—'
                        : '${(_data.aiResolutionRate! * 100).round()}%',
                    accent: scheme.primary,
                  ),
                ),
                SizedBox(
                  width: kpiWidth,
                  child: _KpiCard(
                    label: 'Safety Interventions',
                    value: '${_data.safetyInterventions}',
                    accent: scheme.secondary,
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 20),
        if (wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 65, child: _buildTracker(theme, scheme)),
              const SizedBox(width: 16),
              Expanded(flex: 35, child: _buildPulse(theme, scheme)),
            ],
          )
        else ...[
          _buildTracker(theme, scheme),
          const SizedBox(height: 16),
          _buildPulse(theme, scheme),
        ],
        const SizedBox(height: 20),
        Text('Lifecycle heatmap', style: theme.textTheme.labelLarge),
        const SizedBox(height: 4),
        Text(
          'Friction by journey stage × problem category (demo until lifecycle tags ship).',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        _LifecycleHeatmap(data: _data.heatmap),
        if (_inspecting != null) ...[
          const SizedBox(height: 16),
          _InspectDrawer(
            cluster: _inspecting!,
            onClose: () => setState(() => _inspecting = null),
            onMarkInProgress: () => _markInProgress(_inspecting!),
            onMarkShipped: () => _markShipped(_inspecting!),
          ),
        ],
      ],
      ),
    );
  }

  Widget _buildTracker(ThemeData theme, ColorScheme scheme) {
    final triggered = _buildQueueOnly
        ? _data.clusters.where((c) => c.isBuildQueue).toList()
        : _data.triggered;
    final emerging = _buildQueueOnly ? const <ProblemCluster>[] : _data.emerging;
    final inProgress = _data.clusters
        .where((c) => c.status == ClusterStatus.inProgress)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Build Solution tracker', style: theme.textTheme.labelLarge),
        const SizedBox(height: 4),
        Text(
          'Developers: export spec → Yuzu card → ship → mark shipped → prove 30d.',
          style: theme.textTheme.bodySmall,
        ),
        if (inProgress.isNotEmpty && !_buildQueueOnly) ...[
          const SizedBox(height: 8),
          Text(
            'In progress: ${inProgress.map((c) => c.yuzuTaskId ?? c.title).join(' · ')}',
            style: theme.textTheme.bodySmall,
          ),
        ],
        const SizedBox(height: 8),
        if (triggered.isEmpty)
          Text(
            _buildQueueOnly
                ? 'Build Solution queue is empty.'
                : 'No clusters at threshold yet.',
            style: theme.textTheme.bodyMedium,
          )
        else
          ...triggered.map(
            (c) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: scheme.errorContainer.withValues(alpha: 0.55),
                child: InkWell(
                  onTap: () => setState(() => _inspecting = c),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'TRIGGERED (${c.uniqueCount}/${KeywordTaxonomy.buildSolutionThreshold} unique users)',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: scheme.onErrorContainer,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          c.title,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: scheme.onErrorContainer,
                          ),
                        ),
                        if (c.spikePercent != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            'Spike +${c.spikePercent}% this week',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onErrorContainer,
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            TextButton(
                              onPressed: () =>
                                  setState(() => _inspecting = c),
                              child: const Text('View quotes'),
                            ),
                            TextButton(
                              onPressed: () => _exportCluster(c),
                              child: const Text('Export spec'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(height: 8),
        Text('Emerging problems', style: theme.textTheme.labelLarge),
        const SizedBox(height: 8),
        if (emerging.isEmpty)
          Text('No emerging clusters.', style: theme.textTheme.bodyMedium)
        else
          ...emerging.map(
            (c) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: InkWell(
                onTap: () => setState(() => _inspecting = c),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(c.title, style: theme.textTheme.bodyMedium),
                        ),
                        Text(
                          '${c.uniqueCount}/${KeywordTaxonomy.buildSolutionThreshold}',
                          style: theme.textTheme.labelMedium,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    LinearProgressIndicator(
                      value: c.progressTowardBuild,
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildPulse(ThemeData theme, ColorScheme scheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Trust, safety & live pulse', style: theme.textTheme.labelLarge),
        const SizedBox(height: 8),
        ..._data.safetyQueue.map(
          (item) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border(
                  left: BorderSide(color: scheme.error, width: 3),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.only(left: 10, top: 4, bottom: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.reason, style: theme.textTheme.labelMedium),
                    Text(item.snippet, style: theme.textTheme.bodySmall),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 4,
                      children: [
                        TextButton(
                          onPressed: () =>
                              _safetyAction(item, approve: true),
                          child: const Text('Approve'),
                        ),
                        TextButton(
                          onPressed: () =>
                              _safetyAction(item, approve: false),
                          child: const Text('Delete & warn'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text('Service gap leaderboard', style: theme.textTheme.labelLarge),
        const SizedBox(height: 4),
        ..._data.serviceGaps.asMap().entries.map((e) {
          final i = e.key + 1;
          final g = e.value;
          return ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text('$i. ${g.label}'),
            trailing: Text('${g.count}', style: theme.textTheme.labelLarge),
          );
        }),
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final String value;
  final List<String> options;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownMenu<String>(
      label: Text(label),
      initialSelection: value,
      dropdownMenuEntries: [
        for (final o in options)
          DropdownMenuEntry(value: o, label: o),
      ],
      onSelected: (v) {
        if (v != null) onChanged(v);
      },
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.label,
    required this.value,
    required this.accent,
  });

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: accent, width: 3)),
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: theme.textTheme.labelMedium),
            const SizedBox(height: 6),
            Text(value, style: theme.textTheme.headlineSmall),
          ],
        ),
      ),
    );
  }
}

class _LifecycleHeatmap extends StatelessWidget {
  const _LifecycleHeatmap({required this.data});

  final Map<String, Map<String, int>> data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stages = KeywordAnalyticsDemo.lifecycleStages;
    final rows = data.keys.toList();
    var max = 1;
    for (final row in data.values) {
      for (final v in row.values) {
        if (v > max) max = v;
      }
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        headingRowHeight: 36,
        dataRowMinHeight: 36,
        dataRowMaxHeight: 40,
        columns: [
          const DataColumn(label: Text('Category')),
          for (final s in stages) DataColumn(label: Text(s)),
        ],
        rows: [
          for (final cat in rows)
            DataRow(
              cells: [
                DataCell(Text(cat, style: theme.textTheme.bodySmall)),
                for (final s in stages)
                  DataCell(
                    _HeatCell(
                      value: data[cat]?[s] ?? 0,
                      max: max,
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _HeatCell extends StatelessWidget {
  const _HeatCell({required this.value, required this.max});

  final int value;
  final int max;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final t = (value / max).clamp(0.0, 1.0);
    final bg = Color.lerp(
      scheme.surface,
      scheme.primary.withValues(alpha: 0.55),
      t,
    )!;
    return ColoredBox(
      color: bg,
      child: SizedBox(
        width: 56,
        child: Center(
          child: Text(
            '$value',
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ),
      ),
    );
  }
}

class _InspectDrawer extends StatelessWidget {
  const _InspectDrawer({
    required this.cluster,
    required this.onClose,
    required this.onMarkInProgress,
    required this.onMarkShipped,
  });

  final ProblemCluster cluster;
  final VoidCallback onClose;
  final VoidCallback onMarkInProgress;
  final VoidCallback onMarkShipped;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sub = KeywordTaxonomy.byId(cluster.subCategoryId);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
        border: Border(
          top: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(cluster.title, style: theme.textTheme.titleMedium),
                ),
                IconButton(
                  onPressed: onClose,
                  icon: const AppIcon(GudgideIcon.close),
                  tooltip: 'Close',
                ),
              ],
            ),
            Text(
              '${sub?.label ?? cluster.subCategoryId} · '
              '${cluster.uniqueCount} unique users · ${cluster.status.label}',
              style: theme.textTheme.bodySmall,
            ),
            if (cluster.yuzuTaskId != null &&
                cluster.yuzuTaskId!.trim().isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'Yuzu: ${cluster.yuzuTaskId}'
                '${cluster.roadmapNote != null ? ' · ${cluster.roadmapNote}' : ''}',
                style: theme.textTheme.bodySmall,
              ),
            ],
            if (cluster.corridorBreakdown.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Corridors: ${cluster.corridorBreakdown.entries.map((e) => '${e.key} ${e.value}').join(' · ')}',
                style: theme.textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: 8),
            Text('Anonymised quotes', style: theme.textTheme.labelLarge),
            if (cluster.sampleQuotes.isEmpty)
              Text('No quotes yet.', style: theme.textTheme.bodySmall)
            else
              ...cluster.sampleQuotes.map(
                (q) => Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('“$q”', style: theme.textTheme.bodyMedium),
                ),
              ),
            const SizedBox(height: 8),
            Text(
              'Summary: Users are hitting the same friction point repeatedly. '
              'Prioritise a guided checklist or partner workflow for this cluster.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                FilledButton(
                  onPressed: cluster.status == ClusterStatus.shipped
                      ? null
                      : onMarkInProgress,
                  child: const Text('Mark In-Progress'),
                ),
                OutlinedButton(
                  onPressed: cluster.status == ClusterStatus.shipped
                      ? null
                      : onMarkShipped,
                  child: const Text('Mark Shipped'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
