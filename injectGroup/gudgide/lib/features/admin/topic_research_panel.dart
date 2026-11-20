import 'package:flutter/material.dart';
import 'package:gudgide/core/profile_change_policy.dart';
import 'package:gudgide/features/admin/research_freshness.dart';
import 'package:gudgide/features/chat/chat_topic_taxonomy.dart';
import 'package:gudgide/services/topic_research_service.dart';
import 'package:gudgide/widgets/top_notice.dart';
import 'package:url_launcher/url_launcher.dart';

/// Admin: the AI's dated, sourced research under every chat `#topic`.
///
/// Staff-only notes for learning and for checking the AI. They are not shown to
/// members and chat does not answer from them (docs/design/topic-research.md).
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final byBucket = <String, List<ChatTopic>>{};
    for (final topic in researchTopics) {
      byBucket.putIfAbsent(topic.bucket, () => []).add(topic);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Topic research', style: theme.textTheme.titleLarge),
        const SizedBox(height: 4),
        Text(
          'The AI researches every chat topic with live web search and renews '
          'each brief on a review date. These are staff notes: members do not '
          'see them and chat does not answer from them. Check the sources '
          'before relying on a number.',
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 12),
        StreamBuilder<Map<String, TopicResearch>>(
          stream: _service.watchAll(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Text(
                'Could not load research: ${snapshot.error}',
                style: theme.textTheme.bodyMedium,
              );
            }
            if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Center(child: CircularProgressIndicator()),
              );
            }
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
            final needAttention = researchTopics
                .where(
                  (t) => switch (freshnessOf(t)) {
                    ResearchFreshness.overdue ||
                    ResearchFreshness.dueSoon => true,
                    _ => false,
                  },
                )
                .length;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '$researchedCount of ${researchTopics.length} topics researched'
                  ' · $needAttention due or overdue',
                  style: theme.textTheme.labelLarge,
                ),
                const SizedBox(height: 8),
                for (final entry in byBucket.entries)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ExpansionTile(
                      title: Text(entry.key),
                      subtitle: Text(
                        '${entry.value.where((t) => research[t.tag]?.researched ?? false).length}'
                        ' of ${entry.value.length} researched',
                      ),
                      children: [
                        for (final topic in entry.value)
                          _TopicTile(
                            topic: topic,
                            research: research[topic.tag],
                            freshness: freshnessOf(topic),
                            busy: _busyTags.contains(topic.tag),
                            onRefresh: () => _refresh(topic.tag),
                          ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _TopicTile extends StatelessWidget {
  const _TopicTile({
    required this.topic,
    required this.research,
    required this.freshness,
    required this.busy,
    required this.onRefresh,
  });

  final ChatTopic topic;
  final TopicResearch? research;
  final ResearchFreshness freshness;
  final bool busy;
  final VoidCallback onRefresh;

  static String _date(DateTime? d) =>
      d == null ? 'n/a' : ProfileChangePolicy.formatDate(d);

  Future<void> _open(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final r = research;
    final subtitle = r != null && r.researched
        ? '${freshness.label} · researched ${_date(r.researchedAt)}'
              ' · next ${_date(r.nextResearchAt)}'
        : freshness.label;
    return ExpansionTile(
      title: Text('#${topic.tag}'),
      subtitle: Text(subtitle),
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Journey stages ${topic.stages.join(', ')}'
          '${topic.corridor == null ? '' : ' · ${topic.corridor} corridor only'}'
          '${r?.isoTier == null ? '' : ' · Tier ${r!.isoTier}, renews every ${r.cycleDays} days'}'
          '${r?.researchVersion == null ? '' : ' · version ${r!.researchVersion}'}',
          style: theme.textTheme.bodySmall,
        ),
        if (r?.lastError != null) ...[
          const SizedBox(height: 8),
          Text(
            r!.researched
                ? 'The last refresh failed (${r.lastError}). Showing the previous brief.'
                : 'Research failed (${r.lastError}). It will retry tomorrow.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
        ],
        if (r != null && r.researched) ...[
          const SizedBox(height: 8),
          Text(r.summary!),
          if (r.whatChangedSinceLast != null)
            _Block(
              title: 'What changed since last time',
              lines: [r.whatChangedSinceLast!],
            ),
          _Block(
            title: 'Key facts',
            lines: [for (final f in r.keyFacts) '${f.fact} (as of ${f.asOf})'],
          ),
          _Block(title: 'Questions members ask', lines: r.commonQuestions),
          _Block(title: 'Watch out for', lines: r.pitfalls),
          if (r.corridorNotes != null)
            _Block(title: 'Nigeria to UK', lines: [r.corridorNotes!]),
          if (r.whatChangesOften != null)
            _Block(title: 'What changes often', lines: [r.whatChangesOften!]),
          if (r.sources.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('Sources', style: theme.textTheme.labelLarge),
            Wrap(
              spacing: 4,
              children: [
                for (final s in r.sources)
                  TextButton(
                    onPressed: () => _open(s.url),
                    child: Text(s.title),
                  ),
              ],
            ),
          ],
        ],
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(
            onPressed: busy ? null : onRefresh,
            child: Text(
              busy
                  ? 'Researching…'
                  : (r?.researched ?? false)
                  ? 'Research again now'
                  : 'Research now',
            ),
          ),
        ),
      ],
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
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.labelLarge),
          for (final line in lines) Text('• $line'),
        ],
      ),
    );
  }
}
