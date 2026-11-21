import 'package:flutter/material.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/staff_knowledge_catalog.dart';
import 'package:gudgide/features/admin/staff_training_catalog.dart';
import 'package:gudgide/features/admin/staff_tutorial_sheet.dart';
import 'package:gudgide/services/staff_training_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';

/// Privilege-based automated training sessions.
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
        return ListView(
          children: [
            const AppSectionIntro(
              title: 'Training',
              child: Text(
                'Sessions are assigned from your privileges. Work through each '
                'tutorial and mark as read — progress saves to your staff profile.',
              ),
            ),
            for (final def in defs)
              _sessionCard(
                context,
                def: def,
                progress: progress[def.id],
              ),
            if (defs.isEmpty)
              const AppSectionCard(
                title: 'No sessions yet',
                child: Text(
                  'Ask a super admin to grant module privileges so Training '
                  'can enrol you.',
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _sessionCard(
    BuildContext context, {
    required StaffTrainingSessionDef def,
    required StaffTrainingSessionProgress? progress,
  }) {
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
    final status = progress?.isCompleted == true
        ? 'Completed'
        : progress == null
            ? 'Assigning…'
            : done == 0
                ? 'Assigned'
                : 'In progress';
    final ratio = total == 0 ? 0.0 : done / total;

    return AppSectionCard(
      title: def.title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(def.summary),
          const SizedBox(height: 8),
          Text('$status · $done of $total tutorials'),
          const SizedBox(height: 6),
          LinearProgressIndicator(value: ratio),
          const SizedBox(height: 8),
          for (final t in tutorials)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(t.title),
              subtitle: Text(
                progress?.tutorialProgress[t.id]?.completed == true
                    ? 'Completed'
                    : progress?.tutorialProgress[t.id]?.started == true
                        ? 'Reading'
                        : 'Not started',
              ),
              trailing: TextButton(
                onPressed: () => _openTutorial(t, sessionId: def.id),
                child: Text(
                  progress?.tutorialProgress[t.id]?.completed == true
                      ? 'Review'
                      : 'Continue',
                ),
              ),
            ),
        ],
      ),
    );
  }
}
