import 'package:flutter/material.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/staff_knowledge_catalog.dart';
import 'package:gudgide/features/admin/admin_focus.dart';
import 'package:gudgide/features/admin/research_freshness.dart';
import 'package:gudgide/features/chat/chat_topic_taxonomy.dart';
import 'package:gudgide/services/knowledge_library_service.dart';
import 'package:gudgide/services/staff_training_service.dart';
import 'package:gudgide/services/topic_research_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';

/// Knowledge Hub landing — coverage, reading, and backlog KPIs.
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
    return ListView(
      children: [
        AppSectionCard(
          title: 'Your reading',
          child: uid.isEmpty
              ? const Text('Sign in to track tutorial progress.')
              : StreamBuilder<Map<String, TutorialProgress>>(
                  stream: _training.watchAllProgress(uid),
                  builder: (context, snap) {
                    final stats = StaffTrainingService.readingStats(
                      snap.data ?? const {},
                    );
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _kpiRow(
                          context,
                          [
                            _Kpi(
                              'Completed',
                              '${stats.completed}/${stats.totalTutorials}',
                            ),
                            _Kpi('Reading', '${stats.reading}'),
                            _Kpi('Missing', '${stats.missing}'),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ActionChip(
                              label: const Text('Open Training'),
                              onPressed: () => _jump('training'),
                            ),
                            ActionChip(
                              label: const Text('Browse Library'),
                              onPressed: () => _jump('library'),
                            ),
                            ActionChip(
                              label: const Text('Ask Guide'),
                              onPressed: () => _jump('guide'),
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
        ),
        AppSectionCard(
          title: 'ISO grounding',
          child: StreamBuilder(
            stream: _library.watchSources(),
            builder: (context, sourcesSnap) {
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
              final pending = sources.where((s) => s.pendingReview).length;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _kpiRow(
                    context,
                    [
                      _Kpi('Sources', '${sources.length}'),
                      _Kpi('Overdue', '$overdue'),
                      _Kpi('Pending review', '$pending'),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ActionChip(
                    label: Text(
                      pending == 0
                          ? 'Open Reviews'
                          : 'Open Reviews ($pending)',
                    ),
                    onPressed: () => _jump('reviews'),
                  ),
                ],
              );
            },
          ),
        ),
        AppSectionCard(
          title: 'Topic research coverage',
          child: StreamBuilder(
            stream: _topics.watchAll(),
            builder: (context, snap) {
              final rows = snap.data ?? const {};
              final researched = researchTopics
                  .where((t) => rows.containsKey(t.tag))
                  .length;
              final total = researchTopics.length;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('$researched of $total topics researched'),
                  const SizedBox(height: 8),
                  ActionChip(
                    label: const Text('Open Topics'),
                    onPressed: () => _jump('topics'),
                  ),
                ],
              );
            },
          ),
        ),
        AppSectionCard(
          title: 'Category coverage',
          child: Column(
            children: [
              for (final cat in StaffKnowledgeCatalog.categoryOrder)
                if (cat != StaffKnowledgeCategory.isoGrounding)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(cat.label),
                    subtitle: Text(
                      '${StaffKnowledgeCatalog.forCategory(cat).length} tutorials',
                    ),
                    trailing: TextButton(
                      onPressed: () => _jump('library'),
                      child: const Text('Browse'),
                    ),
                  ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _kpiRow(BuildContext context, List<_Kpi> items) {
    return Row(
      children: [
        for (final k in items)
          Expanded(
            child: Column(
              children: [
                Text(
                  k.value,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                Text(k.label, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
      ],
    );
  }
}

class _Kpi {
  const _Kpi(this.label, this.value);
  final String label;
  final String value;
}
