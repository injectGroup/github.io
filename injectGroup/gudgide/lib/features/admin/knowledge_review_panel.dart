import 'package:flutter/material.dart';
import 'package:gudgide/services/knowledge_review_service.dart';
import 'package:gudgide/widgets/top_notice.dart';
import 'package:url_launcher/url_launcher.dart';

/// Admin: Tier 1 corpus changes — Approve or Leave for now.
class KnowledgeReviewPanel extends StatefulWidget {
  const KnowledgeReviewPanel({super.key, this.service});

  final KnowledgeReviewService? service;

  @override
  State<KnowledgeReviewPanel> createState() => _KnowledgeReviewPanelState();
}

class _KnowledgeReviewPanelState extends State<KnowledgeReviewPanel> {
  late final KnowledgeReviewService _service =
      widget.service ?? KnowledgeReviewService();
  final Set<String> _busyIds = <String>{};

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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Knowledge reviews', style: theme.textTheme.titleLarge),
        const SizedBox(height: 4),
        Text(
          'When an official guidance page changes, review it here. '
          'Approve updates advice in the app. Leave for now keeps the last approved version.',
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 12),
        StreamBuilder<List<PendingKnowledgeReview>>(
          stream: _service.watchPendingReviews(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Text(
                'Could not load reviews: ${snapshot.error}',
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
            final items = snapshot.data ?? const <PendingKnowledgeReview>[];
            if (items.isEmpty) {
              return const Text('No guidance pages waiting for review.');
            }
            return Column(
              children: [
                for (final item in items) ...[
                  Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(item.title, style: theme.textTheme.titleMedium),
                          if (item.wasDeferred) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Left for now — still using the last approved version.',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: theme.colorScheme.tertiary,
                              ),
                            ),
                          ],
                          const SizedBox(height: 8),
                          Text(item.plainEnglish),
                          const SizedBox(height: 8),
                          Text(
                            'What changed',
                            style: theme.textTheme.labelLarge,
                          ),
                          const SizedBox(height: 4),
                          Text(item.changeSummary),
                          if (item.sourceUrl != null) ...[
                            const SizedBox(height: 8),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton(
                                onPressed: () => _openSource(item.sourceUrl),
                                child: const Text('Open official page'),
                              ),
                            ),
                          ],
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              FilledButton(
                                onPressed: _busyIds.contains(item.id)
                                    ? null
                                    : () => _runAction(item, approve: true),
                                child: Text(
                                  _busyIds.contains(item.id)
                                      ? 'Working…'
                                      : 'Approve',
                                ),
                              ),
                              OutlinedButton(
                                onPressed: _busyIds.contains(item.id)
                                    ? null
                                    : () => _runAction(item, approve: false),
                                child: const Text('Leave for now'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}
