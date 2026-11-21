import 'package:flutter/material.dart';
import 'package:gudgide/core/profile_change_policy.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/staff_knowledge_catalog.dart';
import 'package:gudgide/features/admin/research_freshness.dart';
import 'package:gudgide/features/admin/staff_tutorial_sheet.dart';
import 'package:gudgide/services/knowledge_library_service.dart';
import 'package:gudgide/services/staff_training_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:url_launcher/url_launcher.dart';

/// Categorised Knowledge library: System tutorials → module manuals + ISO inventory.
class KnowledgeLibraryPanel extends StatefulWidget {
  const KnowledgeLibraryPanel({
    super.key,
    this.service,
    this.session,
    this.trainingService,
  });

  final KnowledgeLibraryService? service;
  final SessionState? session;
  final StaffTrainingService? trainingService;

  @override
  State<KnowledgeLibraryPanel> createState() => _KnowledgeLibraryPanelState();
}

class _KnowledgeLibraryPanelState extends State<KnowledgeLibraryPanel> {
  late final KnowledgeLibraryService _service =
      widget.service ?? KnowledgeLibraryService();
  late final StaffTrainingService _training =
      widget.trainingService ?? StaffTrainingService();

  static String _date(DateTime? d) =>
      d == null ? 'n/a' : ProfileChangePolicy.formatDate(d);

  Future<void> _open(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _openTutorial(StaffTutorial tutorial) async {
    final uid = widget.session?.profile.uid;
    if (uid == null || uid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in to track reading progress.')),
      );
      return;
    }
    await showStaffTutorialSheet(
      context,
      tutorial: tutorial,
      uid: uid,
      service: _training,
    );
  }

  @override
  Widget build(BuildContext context) {
    final uid = widget.session?.profile.uid ?? '';
    return ListView(
      children: [
        const AppSectionIntro(
          title: 'Library',
          child: Text(
            'System tutorials and module manuals first, then ISO grounding '
            'sources and rules the member AI may cite. Mark tutorials as read '
            'to update Overview coverage.',
          ),
        ),
        StreamBuilder<Map<String, TutorialProgress>>(
          stream: uid.isEmpty
              ? Stream.value(const {})
              : _training.watchAllProgress(uid),
          builder: (context, progressSnap) {
            final progress = progressSnap.data ?? const {};
            return Column(
              children: [
                for (final cat in StaffKnowledgeCatalog.categoryOrder)
                  if (cat != StaffKnowledgeCategory.isoGrounding)
                    _tutorialCategoryCard(cat, progress),
              ],
            );
          },
        ),
        _reach(),
        _isoSources(),
        _rules(),
      ],
    );
  }

  Widget _tutorialCategoryCard(
    StaffKnowledgeCategory cat,
    Map<String, TutorialProgress> progress,
  ) {
    final tutorials = StaffKnowledgeCatalog.forCategory(cat);
    var completed = 0;
    var reading = 0;
    for (final t in tutorials) {
      final p = progress[t.id];
      if (p?.completed == true) {
        completed++;
      } else if (p?.started == true) {
        reading++;
      }
    }
    final missing = tutorials.length - completed - reading;
    return AppSectionCard(
      title: '${cat.label} (${tutorials.length})',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '$completed completed · $reading reading · $missing missing',
          ),
          const SizedBox(height: 4),
          for (final t in tutorials)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(t.title),
              subtitle: Text(
                [
                  t.summary,
                  if (progress[t.id]?.completed == true)
                    'Completed'
                  else if (progress[t.id]?.started == true)
                    'Reading'
                  else
                    'Not started',
                ].join(' · '),
              ),
              isThreeLine: true,
              trailing: TextButton(
                onPressed: () => _openTutorial(t),
                child: const Text('Open'),
              ),
            ),
        ],
      ),
    );
  }

  Widget _reach() {
    return AppSectionCard(
      title: 'AI reach',
      child: Column(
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
                        : 'Discover directory: $count live listing'
                            '${count == 1 ? '' : 's'}.',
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
                        : 'AI may cite ${domains.length} websites: '
                            '${domains.join(', ')}.',
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _isoSources() {
    return StreamBuilder<List<KnowledgeSource>>(
      stream: _service.watchSources(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Text('Could not load the library: ${snapshot.error}');
        }
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final now = DateTime.now();
        final rows = [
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
          return const AppSectionCard(
            title: 'ISO grounding · Official sources',
            child: Text('No sources in the library yet.'),
          );
        }
        final overdue =
            rows.where((r) => r.freshness == ResearchFreshness.overdue).length;
        return AppSectionCard(
          title: 'ISO grounding · Official sources (${rows.length})',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('$overdue overdue'),
              for (final row in rows)
                ListTile(
                  contentPadding: EdgeInsets.zero,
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
    );
  }

  Widget _rules() {
    return StreamBuilder<List<KnowledgeRule>>(
      stream: _service.watchRules(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Text('Could not load verified rules: ${snapshot.error}');
        }
        final rules = [...?snapshot.data]
          ..sort((a, b) => a.title.compareTo(b.title));
        if (snapshot.hasData && rules.isEmpty) {
          return const AppSectionCard(
            title: 'ISO grounding · Verified rules',
            child: Text('No verified rules yet.'),
          );
        }
        if (rules.isEmpty) return const SizedBox.shrink();
        final inactive = rules.where((r) => !r.chatUses).length;
        return AppSectionCard(
          title: 'ISO grounding · Verified rules (${rules.length})',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                inactive == 0
                    ? 'All in use by chat'
                    : '$inactive not in use by chat',
              ),
              for (final rule in rules)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(rule.title),
                  subtitle: Text(
                    [
                      rule.chatUses
                          ? 'Chat uses this'
                          : 'Chat is not using this',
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
