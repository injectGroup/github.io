import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/profile_change_policy.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/admin/knowledge_hub_chrome.dart';
import 'package:gudgide/features/admin/research_freshness.dart';
import 'package:gudgide/features/chat/chat_topic_taxonomy.dart';
import 'package:gudgide/services/topic_research_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/top_notice.dart';
import 'package:url_launcher/url_launcher.dart';

enum _TopicFilter { all, attention, fresh, missing }

/// Admin: dated, sourced research under every chat `#topic` (Knowledge Hub chrome).
class TopicResearchPanel extends StatefulWidget {
  const TopicResearchPanel({super.key, this.service});

  final TopicResearchService? service;

  @override
  State<TopicResearchPanel> createState() => _TopicResearchPanelState();
}

class _TopicResearchPanelState extends State<TopicResearchPanel> {
  late final TopicResearchService _service =
      widget.service ?? TopicResearchService();
  final Set<String> _busyTags = <String>{};
  _TopicFilter _filter = _TopicFilter.all;
  String? _bucketFilter;

  Future<void> _refresh(String tag) async {
    if (_busyTags.contains(tag)) return;
    setState(() => _busyTags.add(tag));
    final result = await _service.refresh(tag);
    if (!mounted) return;
    setState(() => _busyTags.remove(tag));
    TopNoticeMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result.message ?? (result.ok ? 'Done' : 'Failed')),
      ),
    );
  }

  KnowledgeStatusKind _kind(ResearchFreshness f) => switch (f) {
        ResearchFreshness.overdue => KnowledgeStatusKind.urgent,
        ResearchFreshness.dueSoon => KnowledgeStatusKind.inProgress,
        ResearchFreshness.fresh => KnowledgeStatusKind.completed,
        ResearchFreshness.notResearched => KnowledgeStatusKind.todo,
      };

  Future<void> _openDetail({
    required ChatTopic topic,
    required TopicResearch? research,
    required ResearchFreshness freshness,
  }) async {
    final busy = _busyTags.contains(topic.tag);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: false,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        final r = research;
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              4,
              20,
              20 + MediaQuery.viewInsetsOf(ctx).bottom,
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          '#${topic.tag}',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      KnowledgeStatusTag(
                        label: freshness.label,
                        kind: _kind(freshness),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${topic.bucket} · stages ${topic.stages.join(', ')}'
                    '${topic.corridor == null ? '' : ' · ${topic.corridor} only'}',
                    style: GudGideChromeText.description(ctx),
                  ),
                  if (r?.lastError != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      r!.researched
                          ? 'Last refresh failed (${r.lastError}). Showing previous brief.'
                          : 'Research failed (${r.lastError}). Retries on schedule.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ],
                  if (r != null && r.researched) ...[
                    const SizedBox(height: 14),
                    Text(r.summary!, style: theme.textTheme.bodyLarge),
                    if (r.whatChangedSinceLast != null)
                      _Block(
                        title: 'What changed',
                        lines: [r.whatChangedSinceLast!],
                      ),
                    _Block(
                      title: 'Key facts',
                      lines: [
                        for (final f in r.keyFacts) '${f.fact} (as of ${f.asOf})',
                      ],
                    ),
                    _Block(title: 'Questions members ask', lines: r.commonQuestions),
                    _Block(title: 'Watch out for', lines: r.pitfalls),
                    if (r.corridorNotes != null)
                      _Block(title: 'Nigeria to UK', lines: [r.corridorNotes!]),
                    if (r.whatChangesOften != null)
                      _Block(
                        title: 'What changes often',
                        lines: [r.whatChangesOften!],
                      ),
                    if (r.sources.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        'Sources',
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Wrap(
                        spacing: 4,
                        children: [
                          for (final s in r.sources)
                            TextButton(
                              onPressed: () async {
                                final uri = Uri.tryParse(s.url);
                                if (uri == null) return;
                                await launchUrl(
                                  uri,
                                  mode: LaunchMode.externalApplication,
                                );
                              },
                              child: Text(s.title),
                            ),
                        ],
                      ),
                    ],
                  ],
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: busy
                        ? null
                        : () async {
                            Navigator.pop(ctx);
                            await _refresh(topic.tag);
                          },
                    child: Text(
                      busy
                          ? 'Researching…'
                          : (r?.researched ?? false)
                              ? 'Research again now'
                              : 'Research now',
                    ),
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
    final byBucket = <String, List<ChatTopic>>{};
    for (final topic in researchTopics) {
      byBucket.putIfAbsent(topic.bucket, () => []).add(topic);
    }
    final buckets = byBucket.keys.toList()..sort();

    return StreamBuilder<Map<String, TopicResearch>>(
      stream: _service.watchAll(),
      builder: (context, snapshot) {
        final research = snapshot.data ?? const <String, TopicResearch>{};
        final now = DateTime.now();
        ResearchFreshness freshnessOf(ChatTopic t) {
          final r = research[t.tag];
          return researchFreshness(
            researched: r?.researched ?? false,
            nextDue: r?.nextResearchAt,
            now: now,
          );
        }

        final researchedCount = researchTopics
            .where((t) => research[t.tag]?.researched ?? false)
            .length;
        final overdue = researchTopics
            .where((t) => freshnessOf(t) == ResearchFreshness.overdue)
            .length;
        final dueSoon = researchTopics
            .where((t) => freshnessOf(t) == ResearchFreshness.dueSoon)
            .length;
        final missing = researchTopics
            .where((t) => freshnessOf(t) == ResearchFreshness.notResearched)
            .length;
        final attention = overdue + dueSoon;
        final urgent = attention > 0;

        bool matches(ChatTopic t) {
          final f = freshnessOf(t);
          if (_bucketFilter != null && t.bucket != _bucketFilter) return false;
          return switch (_filter) {
            _TopicFilter.all => true,
            _TopicFilter.attention =>
              f == ResearchFreshness.overdue || f == ResearchFreshness.dueSoon,
            _TopicFilter.fresh => f == ResearchFreshness.fresh,
            _TopicFilter.missing => f == ResearchFreshness.notResearched,
          };
        }

        final visible = researchTopics.where(matches).toList(growable: false);

        return ListView(
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            KnowledgeFocusCard(
              title: urgent
                  ? 'Priority: renew topic research'
                  : missing > 0
                      ? 'Fill missing topic briefs'
                      : 'Topic research is current',
              detail: urgent
                  ? '$attention topic${attention == 1 ? '' : 's'} due or overdue. '
                      'Staff notes only — not shown to members and not used to answer chat.'
                  : 'AI renews briefs on a review date. Check sources before relying on numbers.',
              progress: researchedCount == 0
                  ? 0.08
                  : (researchedCount / researchTopics.length).clamp(0.08, 1.0),
              progressLabel:
                  '$researchedCount of ${researchTopics.length} researched · $attention need attention',
              urgent: urgent,
              onTap: urgent
                  ? () => setState(() => _filter = _TopicFilter.attention)
                  : null,
            ),
            const SizedBox(height: KnowledgeHubChrome.sectionGap),
            LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 720;
                final tileW = wide
                    ? (constraints.maxWidth - KnowledgeHubChrome.tileGap * 3) /
                        4
                    : (constraints.maxWidth - KnowledgeHubChrome.tileGap) / 2;
                return Wrap(
                  spacing: KnowledgeHubChrome.tileGap,
                  runSpacing: KnowledgeHubChrome.tileGap,
                  children: [
                    KnowledgeKpiTile(
                      width: tileW,
                      icon: GudgideIcon.warning,
                      label: 'Attention',
                      value: '$attention',
                      detail: '$overdue overdue · $dueSoon soon',
                      accent: urgent
                          ? Theme.of(context).colorScheme.error
                          : GudGideColors.goldBright,
                      onTap: () =>
                          setState(() => _filter = _TopicFilter.attention),
                    ),
                    KnowledgeKpiTile(
                      width: tileW,
                      icon: GudgideIcon.checkCircle,
                      label: 'Researched',
                      value: '$researchedCount',
                      detail: 'of ${researchTopics.length} topics',
                      accent: GudGideColors.success,
                      onTap: () => setState(() => _filter = _TopicFilter.fresh),
                    ),
                    KnowledgeKpiTile(
                      width: tileW,
                      icon: GudgideIcon.tag,
                      label: 'Missing',
                      value: '$missing',
                      detail: 'Never researched',
                      accent: GudGideColors.primary,
                      onTap: () =>
                          setState(() => _filter = _TopicFilter.missing),
                    ),
                    KnowledgeKpiTile(
                      width: tileW,
                      icon: GudgideIcon.folder,
                      label: 'Buckets',
                      value: '${buckets.length}',
                      detail: _bucketFilter ?? 'All categories',
                      accent: Theme.of(context).colorScheme.tertiary,
                      onTap: () => setState(() {
                        _bucketFilter = null;
                        _filter = _TopicFilter.all;
                      }),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: KnowledgeHubChrome.sectionGap),
            AppSectionCard(
              title: 'About topic research',
              child: Text(
                'These are staff learning notes. Members never see them and chat '
                'does not answer from them. Prefer official sources when a number matters.',
                style: GudGideChromeText.description(context),
              ),
            ),
            const SizedBox(height: KnowledgeHubChrome.sectionGap),
            KnowledgeFilterBar(
              labels: [
                'All (${researchTopics.length})',
                'Attention ($attention)',
                'Fresh',
                'Missing ($missing)',
              ],
              selectedIndex: _TopicFilter.values.indexOf(_filter),
              onSelected: (i) =>
                  setState(() => _filter = _TopicFilter.values[i]),
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  FilterChip(
                    label: const Text('All buckets'),
                    selected: _bucketFilter == null,
                    onSelected: (_) => setState(() => _bucketFilter = null),
                    showCheckmark: false,
                  ),
                  const SizedBox(width: 8),
                  for (final b in buckets) ...[
                    FilterChip(
                      label: Text(b),
                      selected: _bucketFilter == b,
                      onSelected: (_) => setState(() => _bucketFilter = b),
                      showCheckmark: false,
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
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
                title: 'Nothing here',
                child: Text('No topics match this filter.'),
              )
            else
              for (final topic in visible)
                KnowledgeItemCard(
                  title: '#${topic.tag}',
                  subtitle: () {
                    final r = research[topic.tag];
                    final f = freshnessOf(topic);
                    final date = r?.nextResearchAt == null
                        ? 'n/a'
                        : ProfileChangePolicy.formatDate(r!.nextResearchAt!);
                    return '${topic.bucket} · ${f.label} · next $date';
                  }(),
                  statusLabel: freshnessOf(topic).label,
                  statusKind: _kind(freshnessOf(topic)),
                  leadingComplete:
                      freshnessOf(topic) == ResearchFreshness.fresh,
                  openLabel: 'Open',
                  onOpen: () => _openDetail(
                    topic: topic,
                    research: research[topic.tag],
                    freshness: freshnessOf(topic),
                  ),
                ),
          ],
        );
      },
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({required this.title, required this.lines});

  final String title;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    if (lines.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          for (final line in lines) Text('• $line'),
        ],
      ),
    );
  }
}
