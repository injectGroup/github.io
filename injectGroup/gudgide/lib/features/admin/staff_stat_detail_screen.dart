import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/admin_privileges.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/staff_knowledge_catalog.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/admin/admin_focus.dart';
import 'package:gudgide/services/staff_contribution_service.dart';
import 'package:gudgide/services/staff_training_service.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/app_section_card.dart';

enum StaffStatKind {
  role,
  access,
  targets,
  engagement,
  feedback,
  reviews,
  knowledge,
}

extension StaffStatKindX on StaffStatKind {
  String get title => switch (this) {
        StaffStatKind.role => 'Role',
        StaffStatKind.access => 'Access',
        StaffStatKind.targets => 'Targets',
        StaffStatKind.engagement => 'Engagement',
        StaffStatKind.feedback => 'Feedback tickets',
        StaffStatKind.reviews => 'Reviews',
        StaffStatKind.knowledge => 'Knowledge',
      };

  String? get adminDeepLink => switch (this) {
        StaffStatKind.feedback => 'admin.dashboard.feedback',
        StaffStatKind.reviews => 'admin.safety.flags',
        StaffStatKind.knowledge => 'admin.knowledge.overview',
        StaffStatKind.access => 'admin.team.privileges',
        _ => null,
      };
}

/// Full detail for one Staff ID KPI — work list or knowledge reading honesty.
class StaffStatDetailScreen extends StatefulWidget {
  const StaffStatDetailScreen({
    super.key,
    required this.kind,
    required this.uid,
    required this.snapshot,
    this.service,
  });

  final StaffStatKind kind;
  final String uid;
  final StaffContributionSnapshot snapshot;
  final StaffContributionService? service;

  static Future<void> open(
    BuildContext context, {
    required StaffStatKind kind,
    required String uid,
    required StaffContributionSnapshot snapshot,
    StaffContributionService? service,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StaffStatDetailScreen(
          kind: kind,
          uid: uid,
          snapshot: snapshot,
          service: service,
        ),
      ),
    );
  }

  @override
  State<StaffStatDetailScreen> createState() => _StaffStatDetailScreenState();
}

class _StaffStatDetailScreenState extends State<StaffStatDetailScreen> {
  late final StaffContributionService _service =
      widget.service ?? StaffContributionService();
  late Future<Object?> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<Object?> _load() {
    return switch (widget.kind) {
      StaffStatKind.feedback => _service.loadFeedbackWork(widget.uid),
      StaffStatKind.reviews => _service.loadReviewWork(widget.uid),
      StaffStatKind.knowledge => _service.loadKnowledgeProgress(widget.uid),
      _ => Future.value(null),
    };
  }

  @override
  Widget build(BuildContext context) {
    final snap = widget.snapshot;
    final link = widget.kind.adminDeepLink;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.kind.title),
        actions: [
          if (link != null)
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                AdminFocus.requestDeepLink(link);
              },
              child: const Text('Open Admin'),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          AppSectionCard(
            title: snap.displayName,
            child: Text(
              _summary(snap),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          const SizedBox(height: 8),
          FutureBuilder<Object?>(
            future: _future,
            builder: (context, asyncSnap) {
              if (asyncSnap.hasError) {
                return Text('Could not load detail: ${asyncSnap.error}');
              }
              if (!asyncSnap.hasData &&
                  (widget.kind == StaffStatKind.feedback ||
                      widget.kind == StaffStatKind.reviews ||
                      widget.kind == StaffStatKind.knowledge)) {
                return const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              return switch (widget.kind) {
                StaffStatKind.role => _RoleDetail(snapshot: snap),
                StaffStatKind.access => _AccessDetail(snapshot: snap),
                StaffStatKind.targets => _TargetsDetail(snapshot: snap),
                StaffStatKind.engagement => _EngagementDetail(snapshot: snap),
                StaffStatKind.feedback => _WorkListDetail(
                    title: 'Feedback they attended',
                    docs: (asyncSnap.data
                            as List<QueryDocumentSnapshot<Map<String, dynamic>>>?) ??
                        const [],
                    empty: 'No feedback tickets reviewed yet.',
                    labelFor: (d) {
                      final data = d.data();
                      return '${data['menu'] ?? 'Feedback'} · ${data['status'] ?? ''}';
                    },
                  ),
                StaffStatKind.reviews => _WorkListDetail(
                    title: 'Reviews closed',
                    docs: (asyncSnap.data
                            as List<QueryDocumentSnapshot<Map<String, dynamic>>>?) ??
                        const [],
                    empty: 'No moderation or escalation reviews yet.',
                    labelFor: (d) {
                      final data = d.data();
                      final path = d.reference.path;
                      if (path.contains('moderationFlags')) {
                        return 'Flag · ${data['reason'] ?? d.id}';
                      }
                      return 'Escalation · ${data['reason'] ?? d.id}';
                    },
                  ),
                StaffStatKind.knowledge => _KnowledgeDetail(
                    progress: (asyncSnap.data
                            as Map<String, TutorialProgress>?) ??
                        const {},
                  ),
              };
            },
          ),
        ],
      ),
    );
  }

  String _summary(StaffContributionSnapshot s) => switch (widget.kind) {
        StaffStatKind.role => s.isSuperAdmin
            ? 'Super admin · full platform ownership'
            : s.isStaff
                ? 'Staff · operations clearance'
                : 'Partner / limited Admin',
        StaffStatKind.access =>
          '${s.accessModules} console module${s.accessModules == 1 ? '' : 's'} granted',
        StaffStatKind.targets =>
          'Ops targets derived from role and open contribution',
        StaffStatKind.engagement =>
          '${s.chatMessages} community message${s.chatMessages == 1 ? '' : 's'} authored (sample up to 100)',
        StaffStatKind.feedback =>
          '${s.feedbackAttended} feedback ticket${s.feedbackAttended == 1 ? '' : 's'} attended',
        StaffStatKind.reviews =>
          '${s.reviewsClosed} review action${s.reviewsClosed == 1 ? '' : 's'} recorded',
        StaffStatKind.knowledge =>
          '${s.knowledge.completed}/${s.knowledge.totalTutorials} tutorials completed · '
              '${s.knowledge.reading} reading · ${s.knowledge.missing} missing',
      };
}

class _RoleDetail extends StatelessWidget {
  const _RoleDetail({required this.snapshot});
  final StaffContributionSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    return AppSectionCard(
      title: 'Roles on account',
      child: Column(
        children: [
          for (final r in snapshot.roles)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: AppIcon(
                r == 'superAdmin'
                    ? GudgideIcon.verifiedUser
                    : GudgideIcon.shield,
              ),
              title: Text(r),
            ),
          if (snapshot.roles.isEmpty)
            const Text('No Admin roles on this account.'),
        ],
      ),
    );
  }
}

class _AccessDetail extends StatelessWidget {
  const _AccessDetail({required this.snapshot});
  final StaffContributionSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final effective = effectiveAdminPrivileges(
      roles: snapshot.roles,
      storedPrivileges: snapshot.privileges,
    );
    return AppSectionCard(
      title: 'Console modules',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (effective.isEmpty)
            const Text('No modules granted.')
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final id in effective)
                  Chip(
                    label: Text(AdminPrivilege.label(id)),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          const SizedBox(height: 8),
          Text(
            'Privileges are assigned by the super admin on Team.',
            style: GudGideChromeText.description(context),
          ),
        ],
      ),
    );
  }
}

class _TargetsDetail extends StatelessWidget {
  const _TargetsDetail({required this.snapshot});
  final StaffContributionSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final s = snapshot;
    final rows = <(String, String)>[
      (
        'Primary focus',
        s.isSuperAdmin
            ? 'Owner of invites, reinstate, and ops tools'
            : 'Keep Safety, deletions, and knowledge queues clear',
      ),
      (
        'Contribution so far',
        '${s.feedbackAttended} feedback · ${s.reviewsClosed} reviews · '
            '${s.knowledge.completed} tutorials',
      ),
      (
        'Engagement',
        '${s.chatMessages} chat messages authored',
      ),
    ];
    return AppSectionCard(
      title: 'Targets & progress',
      child: Column(
        children: [
          for (final row in rows)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(row.$1),
              subtitle: Text(row.$2),
            ),
        ],
      ),
    );
  }
}

class _EngagementDetail extends StatelessWidget {
  const _EngagementDetail({required this.snapshot});
  final StaffContributionSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    return AppSectionCard(
      title: 'Community chat',
      child: Text(
        'Counted ${snapshot.chatMessages} message(s) authored by this staff '
        'account in community rooms (capped sample). Helpful / verified peer '
        'signals stay on the member Progress Card.',
      ),
    );
  }
}

class _WorkListDetail extends StatelessWidget {
  const _WorkListDetail({
    required this.title,
    required this.docs,
    required this.empty,
    required this.labelFor,
  });

  final String title;
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> docs;
  final String empty;
  final String Function(QueryDocumentSnapshot<Map<String, dynamic>>) labelFor;

  @override
  Widget build(BuildContext context) {
    return AppSectionCard(
      title: title,
      child: docs.isEmpty
          ? Text(empty)
          : Column(
              children: [
                for (final d in docs)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(labelFor(d)),
                    subtitle: Text(d.id),
                  ),
              ],
            ),
    );
  }
}

class _KnowledgeDetail extends StatelessWidget {
  const _KnowledgeDetail({required this.progress});
  final Map<String, TutorialProgress> progress;

  @override
  Widget build(BuildContext context) {
    final rows = knowledgeTutorialRows(progress);
    final scheme = Theme.of(context).colorScheme;
    return AppSectionCard(
      title: 'Tutorials · time & honesty',
      child: Column(
        children: [
          Text(
            'Likely read uses dwell time vs the catalog estimate plus Mark as '
            'read. Unlikely means opened or marked without enough time on page.',
            style: GudGideChromeText.description(context),
          ),
          const SizedBox(height: 8),
          for (final row in rows)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: AppIcon(
                switch (row.likelihood) {
                  TutorialReadLikelihood.likely => GudgideIcon.verifiedUser,
                  TutorialReadLikelihood.unlikely => GudgideIcon.warning,
                  TutorialReadLikelihood.unknown => GudgideIcon.circle,
                },
                color: switch (row.likelihood) {
                  TutorialReadLikelihood.likely => GudGideColors.success,
                  TutorialReadLikelihood.unlikely => scheme.error,
                  TutorialReadLikelihood.unknown => scheme.onSurfaceVariant,
                },
              ),
              title: Text(row.tutorial.title),
              subtitle: Text(
                '${row.tutorial.category.label} · '
                '${row.progress.activeSeconds}s · '
                '~${row.tutorial.estimatedMinutes} min · '
                '${row.progress.markedRead ? 'marked read' : (row.progress.started ? 'opened' : 'not started')}',
              ),
            ),
        ],
      ),
    );
  }
}
