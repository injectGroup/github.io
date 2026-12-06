import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/staff_knowledge_catalog.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/admin/knowledge_hub_chrome.dart';
import 'package:gudgide/features/admin/staff_training_catalog.dart';
import 'package:gudgide/features/admin/staff_tutorial_sheet.dart';
import 'package:gudgide/services/staff_training_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';

enum _TrainingFilter { all, assigned, inProgress, completed }

/// Privilege-based automated training — filter bar + task-style session cards.
class StaffTrainingPanel extends StatefulWidget {
  const StaffTrainingPanel({
    super.key,
    required this.session,
    this.service,
  });

  final SessionState session;
  final StaffTrainingService? service;

  @override
  State<StaffTrainingPanel> createState() => _StaffTrainingPanelState();
}

class _StaffTrainingPanelState extends State<StaffTrainingPanel> {
  late final StaffTrainingService _service =
      widget.service ?? StaffTrainingService();
  _TrainingFilter _filter = _TrainingFilter.all;
  String? _expandedSessionId;

  @override
  void initState() {
    super.initState();
    _ensure();
  }

  Future<void> _ensure() async {
    final uid = widget.session.profile.uid;
    if (uid == null || uid.isEmpty) return;
    await _service.ensureAssignedSessions(
      uid: uid,
      privileges: widget.session.adminPrivileges,
      isSuperAdmin: widget.session.roles.contains('superAdmin'),
    );
  }

  Future<void> _openTutorial(
    StaffTutorial tutorial, {
    required String sessionId,
  }) async {
    final uid = widget.session.profile.uid;
    if (uid == null) return;
    await showStaffTutorialSheet(
      context,
      tutorial: tutorial,
      uid: uid,
      sessionId: sessionId,
      service: _service,
    );
  }

  _SessionBucket _bucket(
    StaffTrainingSessionDef def,
    StaffTrainingSessionProgress? progress,
  ) {
    final tutorials = [
      for (final id in def.tutorialIds)
        if (StaffKnowledgeCatalog.byId(id) != null)
          StaffKnowledgeCatalog.byId(id)!,
    ];
    var done = 0;
    var started = 0;
    for (final t in tutorials) {
      final p = progress?.tutorialProgress[t.id];
      if (p?.completed == true) {
        done++;
      } else if (p?.started == true) {
        started++;
      }
    }
    if (progress?.isCompleted == true ||
        (tutorials.isNotEmpty && done == tutorials.length)) {
      return _SessionBucket.completed;
    }
    if (done > 0 || started > 0 || progress?.status == 'in_progress') {
      return _SessionBucket.inProgress;
    }
    return _SessionBucket.assigned;
  }

  @override
  Widget build(BuildContext context) {
    final uid = widget.session.profile.uid ?? '';
    final isSuper = widget.session.roles.contains('superAdmin');
    final defs = StaffTrainingCatalog.sessionsForPrivileges(
      privileges: widget.session.adminPrivileges,
      isSuperAdmin: isSuper,
    );

    if (uid.isEmpty) {
      return const Text('Sign in to load training sessions.');
    }

    return StreamBuilder<Map<String, StaffTrainingSessionProgress>>(
      stream: _service.watchSessions(uid),
      builder: (context, snap) {
        final progress = snap.data ?? const {};
        var assigned = 0;
        var inProgress = 0;
        var completed = 0;
        for (final def in defs) {
          switch (_bucket(def, progress[def.id])) {
            case _SessionBucket.assigned:
              assigned++;
            case _SessionBucket.inProgress:
              inProgress++;
            case _SessionBucket.completed:
              completed++;
          }
        }

        final visible = defs.where((def) {
          final b = _bucket(def, progress[def.id]);
          return switch (_filter) {
            _TrainingFilter.all => true,
            _TrainingFilter.assigned => b == _SessionBucket.assigned,
            _TrainingFilter.inProgress => b == _SessionBucket.inProgress,
            _TrainingFilter.completed => b == _SessionBucket.completed,
          };
        }).toList();

        final focusDef = defs.cast<StaffTrainingSessionDef?>().firstWhere(
              (d) =>
                  d != null &&
                  _bucket(d, progress[d.id]) != _SessionBucket.completed,
              orElse: () => defs.isEmpty ? null : defs.first,
            );
        final focusProgress =
            focusDef == null ? null : progress[focusDef.id];
        final focusTutorials = focusDef == null
            ? const <StaffTutorial>[]
            : [
                for (final id in focusDef.tutorialIds)
                  if (StaffKnowledgeCatalog.byId(id) != null)
                    StaffKnowledgeCatalog.byId(id)!,
              ];
        var focusDone = 0;
        for (final t in focusTutorials) {
          if (focusProgress?.tutorialProgress[t.id]?.completed == true) {
            focusDone++;
          }
        }
        final focusTotal = focusTutorials.length;
        final focusRatio =
            focusTotal == 0 ? 1.0 : focusDone / focusTotal;

        return ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            const AppSectionIntro(
              title: 'Training',
              child: Text(
                'Sessions are assigned from your privileges. Filter by status, '
                'then continue each tutorial — progress saves to your staff profile.',
              ),
            ),
            if (focusDef != null)
              KnowledgeFocusCard(
                title: focusDef.title,
                detail: focusDef.summary,
                progress: focusRatio.clamp(0.05, 1.0),
                progressLabel: '$focusDone of $focusTotal tutorials in this session',
                onTap: () => setState(() {
                  _expandedSessionId = focusDef.id;
                  _filter = _TrainingFilter.all;
                }),
              ),
            if (focusDef != null)
              const SizedBox(height: KnowledgeHubChrome.sectionGap),
            Row(
              children: [
                KnowledgeStatPillCard(
                  label: 'Assigned',
                  value: '$assigned',
                  accent: Theme.of(context).colorScheme.secondary,
                  onTap: () => setState(
                    () => _filter = _TrainingFilter.assigned,
                  ),
                ),
                const SizedBox(width: KnowledgeHubChrome.tileGap),
                KnowledgeStatPillCard(
                  label: 'In progress',
                  value: '$inProgress',
                  accent: GudGideColors.goldBright,
                  onTap: () => setState(
                    () => _filter = _TrainingFilter.inProgress,
                  ),
                ),
                const SizedBox(width: KnowledgeHubChrome.tileGap),
                KnowledgeStatPillCard(
                  label: 'Completed',
                  value: '$completed',
                  accent: GudGideColors.success,
                  onTap: () => setState(
                    () => _filter = _TrainingFilter.completed,
                  ),
                ),
              ],
            ),
            const SizedBox(height: KnowledgeHubChrome.sectionGap),
            KnowledgeFilterBar(
              labels: const ['All', 'Assigned', 'In progress', 'Completed'],
              selectedIndex: _filter.index,
              onSelected: (i) => setState(
                () => _filter = _TrainingFilter.values[i],
              ),
            ),
            const SizedBox(height: KnowledgeHubChrome.sectionGap),
            if (defs.isEmpty)
              const AppSectionCard(
                title: 'No sessions yet',
                child: Text(
                  'Ask a super admin to grant module privileges so Training '
                  'can enrol you.',
                ),
              )
            else if (visible.isEmpty)
              const AppSectionCard(
                title: 'Nothing in this filter',
                child: Text('Try All or another status.'),
              )
            else
              for (final def in visible)
                _SessionBlock(
                  def: def,
                  progress: progress[def.id],
                  bucket: _bucket(def, progress[def.id]),
                  expanded: _expandedSessionId == def.id ||
                      (_expandedSessionId == null && def.id == focusDef?.id),
                  onToggle: () => setState(() {
                    _expandedSessionId =
                        _expandedSessionId == def.id ? null : def.id;
                  }),
                  onOpenTutorial: (t) =>
                      _openTutorial(t, sessionId: def.id),
                ),
          ],
        );
      },
    );
  }
}

enum _SessionBucket { assigned, inProgress, completed }

class _SessionBlock extends StatelessWidget {
  const _SessionBlock({
    required this.def,
    required this.progress,
    required this.bucket,
    required this.expanded,
    required this.onToggle,
    required this.onOpenTutorial,
  });

  final StaffTrainingSessionDef def;
  final StaffTrainingSessionProgress? progress;
  final _SessionBucket bucket;
  final bool expanded;
  final VoidCallback onToggle;
  final ValueChanged<StaffTutorial> onOpenTutorial;

  @override
  Widget build(BuildContext context) {
    final tutorials = [
      for (final id in def.tutorialIds)
        if (StaffKnowledgeCatalog.byId(id) != null)
          StaffKnowledgeCatalog.byId(id)!,
    ];
    var done = 0;
    for (final t in tutorials) {
      if (progress?.tutorialProgress[t.id]?.completed == true) done++;
    }
    final total = tutorials.length;
    final ratio = total == 0 ? 0.0 : done / total;
    final (statusLabel, statusKind) = switch (bucket) {
      _SessionBucket.assigned => ('Assigned', KnowledgeStatusKind.todo),
      _SessionBucket.inProgress => (
          'In progress',
          KnowledgeStatusKind.inProgress
        ),
      _SessionBucket.completed => (
          'Completed',
          KnowledgeStatusKind.completed
        ),
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: KnowledgeHubChrome.sectionGap),
      child: AppSectionCard(
        title: def.title,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(def.summary),
            const SizedBox(height: 10),
            Row(
              children: [
                KnowledgeStatusTag(label: statusLabel, kind: statusKind),
                const Spacer(),
                Text(
                  '$done of $total',
                  style: GudGideChromeText.description(context),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 8,
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: onToggle,
                child: Text(expanded ? 'Hide tutorials' : 'Show tutorials'),
              ),
            ),
            if (expanded) ...[
              const SizedBox(height: 4),
              for (final t in tutorials)
                KnowledgeItemCard(
                  title: t.title,
                  subtitle: '~${t.estimatedMinutes} min · ${t.summary}',
                  statusLabel: progress?.tutorialProgress[t.id]?.completed == true
                      ? 'Completed'
                      : progress?.tutorialProgress[t.id]?.started == true
                          ? 'Reading'
                          : 'To do',
                  statusKind:
                      progress?.tutorialProgress[t.id]?.completed == true
                          ? KnowledgeStatusKind.completed
                          : progress?.tutorialProgress[t.id]?.started == true
                              ? KnowledgeStatusKind.inProgress
                              : KnowledgeStatusKind.todo,
                  leadingComplete:
                      progress?.tutorialProgress[t.id]?.completed == true,
                  openLabel:
                      progress?.tutorialProgress[t.id]?.completed == true
                          ? 'Review'
                          : 'Continue',
                  onOpen: () => onOpenTutorial(t),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
