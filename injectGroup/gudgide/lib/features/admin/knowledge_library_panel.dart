import 'package:flutter/material.dart';
import 'package:gudgide/core/profile_change_policy.dart';
import 'package:gudgide/features/admin/research_freshness.dart';
import 'package:gudgide/services/knowledge_library_service.dart';
import 'package:url_launcher/url_launcher.dart';

/// Admin: everything the AI is grounded on, with when each item was last
/// verified, when it is next due, and whether chat is using it right now.
/// The daily corpus watcher renews official sources; changes to Tier 1 sources
/// wait in Knowledge reviews above. Also shows what members can see in
/// Discover and which websites the AI may cite.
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
          'What the AI answers from. Each item is re-checked on its review '
          'date; the most overdue are listed first. "Chat uses this" means '
          'members get answers from it today.',
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 12),
        _reach(theme),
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
                        '${row.source.chatUses ? 'Chat uses this · ' : 'Chat is not using this · '}'
                        '${row.source.pendingReview ? 'Change waiting for review · ' : ''}'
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
        const SizedBox(height: 12),
        _rules(theme),
      ],
    );
  }

  /// One line each for what members see in Discover and what the AI may cite.
  Widget _reach(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StreamBuilder<int>(
          stream: _service.watchDirectoryCount(),
          builder: (context, snapshot) {
            final count = snapshot.data;
            return Text(
              count == null
                  ? 'Discover directory: loading…'
                  : count == 0
                  ? 'Discover directory: no live listings. Partners appear '
                        'here when a super admin activates them.'
                  : 'Discover directory: $count live listing${count == 1 ? '' : 's'}.',
              style: theme.textTheme.bodyMedium,
            );
          },
        ),
        const SizedBox(height: 4),
        StreamBuilder<List<String>>(
          stream: _service.watchAllowlist(),
          builder: (context, snapshot) {
            final domains = snapshot.data;
            return Text(
              domains == null
                  ? 'AI may cite: loading…'
                  : domains.isEmpty
                  ? 'AI may cite: built-in official websites only (gov.uk, '
                        'nhs.uk, moneyhelper.org.uk, canada.ca, uscis.gov).'
                  : 'AI may cite ${domains.length} websites: ${domains.join(', ')}.',
              style: theme.textTheme.bodyMedium,
            );
          },
        ),
      ],
    );
  }

  Widget _rules(ThemeData theme) {
    return StreamBuilder<List<KnowledgeRule>>(
      stream: _service.watchRules(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Text(
            'Could not load verified rules: ${snapshot.error}',
            style: theme.textTheme.bodyMedium,
          );
        }
        final rules = [...?snapshot.data]
          ..sort((a, b) => a.title.compareTo(b.title));
        if (snapshot.hasData && rules.isEmpty) {
          return const Text('No verified rules yet.');
        }
        if (rules.isEmpty) return const SizedBox.shrink();
        final inactive = rules.where((r) => !r.chatUses).length;
        return Card(
          child: ExpansionTile(
            title: Text('Verified rules (${rules.length})'),
            subtitle: Text(
              inactive == 0 ? 'All in use by chat' : '$inactive not in use by chat',
            ),
            children: [
              for (final rule in rules)
                ListTile(
                  title: Text(rule.title),
                  subtitle: Text(
                    [
                      rule.chatUses ? 'Chat uses this' : 'Chat is not using this',
                      if (rule.partnerId != null) 'Partner ${rule.partnerId}',
                      if (rule.isoTier != null) 'Tier ${rule.isoTier}',
                      if (rule.country != null) rule.country!,
                      if (rule.status != null && rule.status != 'active')
                        rule.status!.replaceAll('_', ' '),
                      'verified ${_date(rule.lastVerifiedAt)}',
                      if (rule.summary != null) rule.summary!,
                    ].join(' · '),
                  ),
                  isThreeLine: rule.summary != null,
                  trailing: rule.sourceUrl == null
                      ? null
                      : TextButton(
                          onPressed: () => _open(rule.sourceUrl!),
                          child: const Text('Open'),
                        ),
                ),
            ],
          ),
        );
      },
    );
  }
}
