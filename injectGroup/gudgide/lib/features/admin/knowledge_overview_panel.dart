import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/staff_knowledge_catalog.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/admin/admin_focus.dart';
import 'package:gudgide/features/admin/knowledge_hub_chrome.dart';
import 'package:gudgide/features/admin/research_freshness.dart';
import 'package:gudgide/features/chat/chat_topic_taxonomy.dart';
import 'package:gudgide/services/knowledge_library_service.dart';
import 'package:gudgide/services/staff_training_service.dart';
import 'package:gudgide/services/topic_research_service.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/app_section_card.dart';

/// Knowledge Hub landing — Dashboard-style focus band + bento KPIs.
class KnowledgeOverviewPanel extends StatefulWidget {
  const KnowledgeOverviewPanel({
    super.key,
    required this.session,
    this.trainingService,
    this.libraryService,
    this.topicService,
  });

  final SessionState session;
  final StaffTrainingService? trainingService;
  final KnowledgeLibraryService? libraryService;
  final TopicResearchService? topicService;

  @override
  State<KnowledgeOverviewPanel> createState() => _KnowledgeOverviewPanelState();
}

class _KnowledgeOverviewPanelState extends State<KnowledgeOverviewPanel> {
  late final StaffTrainingService _training =
      widget.trainingService ?? StaffTrainingService();
  late final KnowledgeLibraryService _library =
      widget.libraryService ?? KnowledgeLibraryService();
  late final TopicResearchService _topics =
      widget.topicService ?? TopicResearchService();

  @override
  void initState() {
    super.initState();
    final uid = widget.session.profile.uid;
    if (uid != null && uid.isNotEmpty) {
      _training
          .ensureAssignedSessions(
            uid: uid,
            privileges: widget.session.adminPrivileges,
            isSuperAdmin: widget.session.roles.contains('superAdmin'),
          )
          .catchError((_) {});
    }
  }

  void _jump(String module) {
    AdminFocus.requestDeepLink('admin.knowledge.$module');
  }

  @override
  Widget build(BuildContext context) {
    final uid = widget.session.profile.uid ?? '';
    final scheme = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        if (uid.isEmpty)
          const AppSectionCard(
            title: 'Knowledge hub',
            child: Text('Sign in to track tutorial progress.'),
          )
        else
          StreamBuilder<Map<String, TutorialProgress>>(
            stream: _training.watchAllProgress(uid),
            builder: (context, progressSnap) {
              return StreamBuilder(
                stream: _library.watchSources(),
                builder: (context, sourcesSnap) {
                  return StreamBuilder(
                    stream: _topics.watchAll(),
                    builder: (context, topicsSnap) {
                      final stats = StaffTrainingService.readingStats(
                        progressSnap.data ?? const {},
                      );
                      final now = DateTime.now();
                      final sources = sourcesSnap.data ?? const [];
                      final overdue = sources.where((s) {
                        return researchFreshness(
                              researched: true,
                              nextDue: s.nextReviewDate,
                              now: now,
                            ) ==
                            ResearchFreshness.overdue;
                      }).length;
                      final pending =
                          sources.where((s) => s.pendingReview).length;
                      final topicRows = topicsSnap.data ?? const {};
                      final researched = researchTopics
                          .where((t) => topicRows.containsKey(t.tag))
                          .length;
                      final topicTotal = researchTopics.length;
                      final completion = stats.totalTutorials == 0
                          ? 0.0
                          : stats.completed / stats.totalTutorials;
                      final urgent = pending > 0 || overdue > 0;
                      final focusTitle = pending > 0
                          ? 'Priority: corpus reviews'
                          : stats.missing > 0
                              ? 'Continue staff training'
                              : overdue > 0
                                  ? 'ISO sources overdue'
                                  : 'Knowledge board is clear';
                      final focusDetail = pending > 0
                          ? '$pending Tier 1 change(s) waiting for Approve or Leave for now.'
                          : stats.missing > 0
                              ? '${stats.missing} tutorial(s) not started · ${stats.reading} in progress.'
                              : overdue > 0
                                  ? '$overdue official source(s) past their review date.'
                                  : 'Tutorials complete and grounding queues are quiet.';

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          KnowledgeFocusCard(
                            title: focusTitle,
                            detail: focusDetail,
                            progress: urgent
                                ? (pending + overdue) == 0
                                    ? 0.2
                                    : (1.0 -
                                            ((pending + overdue) /
                                                (pending +
                                                        overdue +
                                                        stats.completed
                                                            .clamp(1, 999))
                                                    .clamp(1, 999)))
                                        .clamp(0.08, 0.95)
                                : completion.clamp(0.05, 1.0),
                            progressLabel: urgent
                                ? '$pending review(s) · $overdue overdue'
                                : '${stats.completed} of ${stats.totalTutorials} tutorials complete',
                            urgent: urgent,
                            onTap: () => _jump(
                              pending > 0
                                  ? 'reviews'
                                  : stats.missing > 0
                                      ? 'training'
                                      : 'library',
                            ),
                          ),
                          const SizedBox(height: KnowledgeHubChrome.sectionGap),
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final wide = constraints.maxWidth >= 720;
                              final tileW = wide
                                  ? (constraints.maxWidth -
                                          KnowledgeHubChrome.tileGap * 3) /
                                      4
                                  : (constraints.maxWidth -
                                          KnowledgeHubChrome.tileGap) /
                                      2;
                              return Wrap(
                                spacing: KnowledgeHubChrome.tileGap,
                                runSpacing: KnowledgeHubChrome.tileGap,
                                children: [
                                  KnowledgeKpiTile(
                                    width: tileW,
                                    icon: GudgideIcon.checkCircle,
                                    label: 'Completed',
                                    value: '${stats.completed}',
                                    detail:
                                        'of ${stats.totalTutorials} tutorials',
                                    accent: GudGideColors.success,
                                    onTap: () => _jump('training'),
                                  ),
                                  KnowledgeKpiTile(
                                    width: tileW,
                                    icon: GudgideIcon.play,
                                    label: 'Reading',
                                    value: '${stats.reading}',
                                    detail: 'in progress',
                                    accent: GudGideColors.goldBright,
                                    onTap: () => _jump('training'),
                                  ),
                                  KnowledgeKpiTile(
                                    width: tileW,
                                    icon: GudgideIcon.document,
                                    label: 'Missing',
                                    value: '${stats.missing}',
                                    detail: 'not started yet',
                                    accent: scheme.tertiary,
                                    onTap: () => _jump('library'),
                                  ),
                                  KnowledgeKpiTile(
                                    width: tileW,
                                    icon: GudgideIcon.feedback,
                                    label: 'Reviews',
                                    value: '$pending',
                                    detail: overdue == 0
                                        ? 'corpus pending'
                                        : '$overdue source(s) overdue',
                                    accent: pending > 0
                                        ? scheme.error
                                        : scheme.primary,
                                    onTap: () => _jump(
                                      pending > 0 ? 'reviews' : 'library',
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: KnowledgeHubChrome.sectionGap),
                          AppSectionCard(
                            title: 'Quick jumps',
                            child: Column(
                              children: [
                                _JumpTile(
                                  icon: GudgideIcon.verified,
                                  title: 'Training',
                                  detail:
                                      '${stats.completed}/${stats.totalTutorials} complete',
                                  onTap: () => _jump('training'),
                                ),
                                _JumpTile(
                                  icon: GudgideIcon.chat,
                                  title: 'Staff AI Guide',
                                  detail: 'Ask for directions across Admin',
                                  onTap: () => _jump('guide'),
                                ),
                                _JumpTile(
                                  icon: GudgideIcon.tag,
                                  title: 'Topic research',
                                  detail:
                                      '$researched of $topicTotal topics researched',
                                  onTap: () => _jump('topics'),
                                ),
                                _JumpTile(
                                  icon: GudgideIcon.folder,
                                  title: 'Library',
                                  detail:
                                      'System tutorials through ISO grounding',
                                  onTap: () => _jump('library'),
                                ),
                              ],
                            ),
                          ),
                          AppSectionCard(
                            title: 'Categories covered',
                            child: Column(
                              children: [
                                for (final cat
                                    in StaffKnowledgeCatalog.categoryOrder)
                                  if (cat !=
                                      StaffKnowledgeCategory.isoGrounding)
                                    _CategoryCoverageRow(
                                      category: cat,
                                      progress: progressSnap.data ?? const {},
                                      onBrowse: () => _jump('library'),
                                    ),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  );
                },
              );
            },
          ),
      ],
    );
  }
}

class _JumpTile extends StatelessWidget {
  const _JumpTile({
    required this.icon,
    required this.title,
    required this.detail,
    required this.onTap,
  });

  final GudgideIcon icon;
  final String title;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: scheme.primary.withValues(alpha: 0.12),
        child: AppIcon(icon, color: scheme.primary, size: 20, forceSvg: true),
      ),
      title: Text(title),
      subtitle: Text(detail),
      trailing: const AppIcon(GudgideIcon.chevronRight),
      onTap: onTap,
    );
  }
}

class _CategoryCoverageRow extends StatelessWidget {
  const _CategoryCoverageRow({
    required this.category,
    required this.progress,
    required this.onBrowse,
  });

  final StaffKnowledgeCategory category;
  final Map<String, TutorialProgress> progress;
  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) {
    final tutorials = StaffKnowledgeCatalog.forCategory(category);
    var done = 0;
    for (final t in tutorials) {
      if (progress[t.id]?.completed == true) done++;
    }
    final ratio = tutorials.isEmpty ? 0.0 : done / tutorials.length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  category.label,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
              Text(
                '$done/${tutorials.length}',
                style: GudGideChromeText.description(context),
              ),
              TextButton(onPressed: onBrowse, child: const Text('Browse')),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 6,
            ),
          ),
        ],
      ),
    );
  }
}
