import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/profile_change_policy.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/staff_knowledge_catalog.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/admin/knowledge_hub_chrome.dart';
import 'package:gudgide/features/admin/research_freshness.dart';
import 'package:gudgide/features/admin/staff_tutorial_sheet.dart';
import 'package:gudgide/services/knowledge_library_service.dart';
import 'package:gudgide/services/staff_training_service.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/top_notice.dart';
import 'package:url_launcher/url_launcher.dart';

enum _LibraryFilter { all, missing, reading, completed }

/// Categorised Knowledge library with Dashboard-style filters and item cards.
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
  _LibraryFilter _filter = _LibraryFilter.all;
  StaffKnowledgeCategory? _categoryFilter;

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
      TopNoticeMessenger.of(context).showSnackBar(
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

  KnowledgeStatusKind _kind(TutorialProgress? p) {
    if (p?.completed == true) return KnowledgeStatusKind.completed;
    if (p?.started == true) return KnowledgeStatusKind.inProgress;
    return KnowledgeStatusKind.todo;
  }

  String _statusLabel(TutorialProgress? p) {
    if (p?.completed == true) return 'Completed';
    if (p?.started == true) return 'Reading';
    return 'To do';
  }

  bool _matchesFilter(TutorialProgress? p) {
    return switch (_filter) {
      _LibraryFilter.all => true,
      _LibraryFilter.missing => p?.started != true && p?.completed != true,
      _LibraryFilter.reading => p?.started == true && p?.completed != true,
      _LibraryFilter.completed => p?.completed == true,
    };
  }

  @override
  Widget build(BuildContext context) {
    final uid = widget.session?.profile.uid ?? '';
    final scheme = Theme.of(context).colorScheme;

    return StreamBuilder<Map<String, TutorialProgress>>(
      stream: uid.isEmpty
          ? Stream.value(const {})
          : _training.watchAllProgress(uid),
      builder: (context, progressSnap) {
        final progress = progressSnap.data ?? const {};
        final stats = StaffTrainingService.readingStats(progress);

        return ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            const AppSectionIntro(
              title: 'Library',
              child: Text(
                'System tutorials and module manuals first, then ISO grounding. '
                'Filter by reading status and mark tutorials as read to update Overview.',
              ),
            ),
            KnowledgeFocusCard(
              title: stats.missing > 0
                  ? 'Browse missing tutorials'
                  : stats.reading > 0
                      ? 'Finish what you started'
                      : 'Library reading complete',
              detail:
                  '${stats.completed} completed · ${stats.reading} reading · ${stats.missing} missing',
              progress: stats.totalTutorials == 0
                  ? 0.05
                  : (stats.completed / stats.totalTutorials).clamp(0.05, 1.0),
              progressLabel:
                  '${stats.completed} of ${stats.totalTutorials} tutorials marked read',
              onTap: () => setState(() {
                _filter = stats.missing > 0
                    ? _LibraryFilter.missing
                    : stats.reading > 0
                        ? _LibraryFilter.reading
                        : _LibraryFilter.all;
              }),
            ),
            const SizedBox(height: KnowledgeHubChrome.sectionGap),
            Row(
              children: [
                KnowledgeStatPillCard(
                  label: 'To do',
                  value: '${stats.missing}',
                  accent: scheme.secondary,
                  onTap: () =>
                      setState(() => _filter = _LibraryFilter.missing),
                ),
                const SizedBox(width: KnowledgeHubChrome.tileGap),
                KnowledgeStatPillCard(
                  label: 'Reading',
                  value: '${stats.reading}',
                  accent: GudGideColors.goldBright,
                  onTap: () =>
                      setState(() => _filter = _LibraryFilter.reading),
                ),
                const SizedBox(width: KnowledgeHubChrome.tileGap),
                KnowledgeStatPillCard(
                  label: 'Done',
                  value: '${stats.completed}',
                  accent: GudGideColors.success,
                  onTap: () =>
                      setState(() => _filter = _LibraryFilter.completed),
                ),
              ],
            ),
            const SizedBox(height: KnowledgeHubChrome.sectionGap),
            KnowledgeFilterBar(
              labels: const ['All', 'To do', 'Reading', 'Completed'],
              selectedIndex: _filter.index,
              onSelected: (i) => setState(
                () => _filter = _LibraryFilter.values[i],
              ),
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: const Text('All categories'),
                      selected: _categoryFilter == null,
                      onSelected: (_) =>
                          setState(() => _categoryFilter = null),
                      showCheckmark: false,
                    ),
                  ),
                  for (final cat in StaffKnowledgeCatalog.categoryOrder)
                    if (cat != StaffKnowledgeCategory.isoGrounding)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          label: Text(cat.label),
                          selected: _categoryFilter == cat,
                          onSelected: (_) => setState(() {
                            _categoryFilter =
                                _categoryFilter == cat ? null : cat;
                          }),
                          showCheckmark: false,
                        ),
                      ),
                ],
              ),
            ),
            const SizedBox(height: KnowledgeHubChrome.sectionGap),
            for (final cat in StaffKnowledgeCatalog.categoryOrder)
              if (cat != StaffKnowledgeCategory.isoGrounding &&
                  (_categoryFilter == null || _categoryFilter == cat))
                _tutorialCategory(
                  cat,
                  progress,
                ),
            _reach(),
            _isoSources(),
            _rules(),
          ],
        );
      },
    );
  }

  Widget _tutorialCategory(
    StaffKnowledgeCategory cat,
    Map<String, TutorialProgress> progress,
  ) {
    final tutorials = StaffKnowledgeCatalog.forCategory(cat)
        .where((t) => _matchesFilter(progress[t.id]))
        .toList();
    if (tutorials.isEmpty && _filter != _LibraryFilter.all) {
      return const SizedBox.shrink();
    }
    final all = StaffKnowledgeCatalog.forCategory(cat);
    var done = 0;
    for (final t in all) {
      if (progress[t.id]?.completed == true) done++;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: KnowledgeHubChrome.sectionGap),
      child: AppSectionCard(
        title: '${cat.label} · $done/${all.length}',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (tutorials.isEmpty)
              Text(
                'No tutorials in this filter.',
                style: GudGideChromeText.description(context),
              )
            else
              for (final t in tutorials)
                KnowledgeItemCard(
                  title: t.title,
                  subtitle: '~${t.estimatedMinutes} min · ${t.summary}',
                  statusLabel: _statusLabel(progress[t.id]),
                  statusKind: _kind(progress[t.id]),
                  leadingComplete: progress[t.id]?.completed == true,
                  onOpen: () => _openTutorial(t),
                ),
          ],
        ),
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
          const SizedBox(height: 8),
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
              Row(
                children: [
                  KnowledgeStatusTag(
                    label: overdue == 0 ? 'Fresh' : '$overdue overdue',
                    kind: overdue == 0
                        ? KnowledgeStatusKind.completed
                        : KnowledgeStatusKind.urgent,
                  ),
                  const Spacer(),
                  AppIcon(
                    GudgideIcon.document,
                    size: 18,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              for (final row in rows)
                KnowledgeItemCard(
                  title: row.source.title,
                  subtitle:
                      '${row.source.chatUses ? 'Chat uses this' : 'Chat is not using this'}'
                      '${row.source.isoTier == null ? '' : ' · Tier ${row.source.isoTier}'}'
                      ' · ${row.freshness.label}'
                      ' · next ${_date(row.source.nextReviewDate)}',
                  statusLabel: row.source.pendingReview
                      ? 'Pending review'
                      : row.freshness == ResearchFreshness.overdue
                          ? 'Overdue'
                          : 'Active',
                  statusKind: row.source.pendingReview ||
                          row.freshness == ResearchFreshness.overdue
                      ? KnowledgeStatusKind.urgent
                      : KnowledgeStatusKind.completed,
                  leadingComplete: row.source.chatUses,
                  openLabel: row.source.url == null ? 'Details' : 'Open',
                  onOpen: row.source.url == null
                      ? () {}
                      : () => _open(row.source.url!),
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
              KnowledgeStatusTag(
                label: inactive == 0
                    ? 'All in use by chat'
                    : '$inactive not in use',
                kind: inactive == 0
                    ? KnowledgeStatusKind.completed
                    : KnowledgeStatusKind.inProgress,
              ),
              const SizedBox(height: 12),
              for (final rule in rules)
                KnowledgeItemCard(
                  title: rule.title,
                  subtitle: [
                    rule.chatUses
                        ? 'Chat uses this'
                        : 'Chat is not using this',
                    if (rule.partnerId != null) 'Partner ${rule.partnerId}',
                    if (rule.isoTier != null) 'Tier ${rule.isoTier}',
                    if (rule.country != null) rule.country!,
                    'verified ${_date(rule.lastVerifiedAt)}',
                    if (rule.summary != null) rule.summary!,
                  ].join(' · '),
                  statusLabel:
                      rule.chatUses ? 'Active' : 'Inactive',
                  statusKind: rule.chatUses
                      ? KnowledgeStatusKind.completed
                      : KnowledgeStatusKind.todo,
                  leadingComplete: rule.chatUses,
                  openLabel: rule.sourceUrl == null ? 'Details' : 'Open',
                  onOpen: rule.sourceUrl == null
                      ? () {}
                      : () => _open(rule.sourceUrl!),
                ),
            ],
          ),
        );
      },
    );
  }
}
