import 'package:flutter/material.dart';
import 'package:gudgide/core/profile_change_policy.dart';
import 'package:gudgide/features/admin/research_freshness.dart';
import 'package:gudgide/services/knowledge_library_service.dart';
import 'package:url_launcher/url_launcher.dart';

/// Admin: the official sources the AI is grounded on, with when each was last
/// verified and when it is next due. The daily corpus watcher renews them;
/// changes to Tier 1 sources wait in Knowledge reviews above.
class KnowledgeLibraryPanel extends StatefulWidget {
  const KnowledgeLibraryPanel({super.key, this.service});

  final KnowledgeLibraryService? service;

  @override
  State<KnowledgeLibraryPanel> createState() => _KnowledgeLibraryPanelState();
}

class _KnowledgeLibraryPanelState extends State<KnowledgeLibraryPanel> {
  late final KnowledgeLibraryService _service =
      widget.service ?? KnowledgeLibraryService();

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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Knowledge library', style: theme.textTheme.titleLarge),
        const SizedBox(height: 4),
        Text(
          'Official sources the AI answers from. Each is re-checked on its '
          'review date; the most overdue are listed first.',
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 12),
        StreamBuilder<List<KnowledgeSource>>(
          stream: _service.watchSources(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Text(
                'Could not load the library: ${snapshot.error}',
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
            final now = DateTime.now();
            final rows =
                [
                  for (final s in snapshot.data ?? const <KnowledgeSource>[])
                    (
                      source: s,
                      freshness: researchFreshness(
                        researched: true,
                        nextDue: s.nextReviewDate,
                        now: now,
                      ),
                    ),
                ]..sort((a, b) {
                  final byDue = (a.source.nextReviewDate ?? DateTime(0))
                      .compareTo(b.source.nextReviewDate ?? DateTime(0));
                  return byDue != 0
                      ? byDue
                      : a.source.title.compareTo(b.source.title);
                });
            if (rows.isEmpty) {
              return const Text('No sources in the library yet.');
            }
            final overdue = rows
                .where((r) => r.freshness == ResearchFreshness.overdue)
                .length;
            return Card(
              child: ExpansionTile(
                title: Text('Official sources (${rows.length})'),
                subtitle: Text('$overdue overdue'),
                children: [
                  for (final row in rows)
                    ListTile(
                      title: Text(row.source.title),
                      subtitle: Text(
                        '${row.source.pendingReview ? 'Waiting for review · ' : ''}'
                        '${row.source.isoTier == null ? '' : 'Tier ${row.source.isoTier} · '}'
                        '${row.freshness.label} · verified ${_date(row.source.lastVerifiedAt)}'
                        ' · next review ${_date(row.source.nextReviewDate)}',
                      ),
                      trailing: row.source.url == null
                          ? null
                          : TextButton(
                              onPressed: () => _open(row.source.url!),
                              child: const Text('Open'),
                            ),
                    ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}
