import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/org_departments.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// Live org roster (FeatureFlags.organization only).
class TeamLiveDepartmentsPanel extends StatelessWidget {
  const TeamLiveDepartmentsPanel({
    super.key,
    required this.session,
    this.firestore,
  });

  final SessionState session;
  final FirebaseFirestore? firestore;

  @override
  Widget build(BuildContext context) {
    final db = firestore ?? FirebaseFirestore.instance;
    final isSuper = session.roles.contains('superAdmin');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionIntro(
          title: 'Live departments',
          child: Text(
            'Staff by department from employment fields. Moves are audited.',
            style: GudGideChromeText.description(context),
          ),
        ),
        if (isSuper)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.tonal(
                onPressed: () => _seedCatalog(context),
                child: const Text('Seed department catalog'),
              ),
            ),
          ),
        for (final dept in GudGideOrg.departments)
          AppSectionCard(
            title: dept.label,
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: db
                  .collection('users')
                  .where('roles', arrayContains: 'staff')
                  .where('staffDepartmentId', isEqualTo: dept.id)
                  .limit(40)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Text('Could not load roster: ${snapshot.error}');
                }
                if (!snapshot.hasData) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                final docs = snapshot.data!.docs;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '${docs.length} staff · Admin: ${dept.adminSurface}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 8),
                    if (docs.isEmpty)
                      const Text('No staff in this department yet.')
                    else
                      for (final doc in docs)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            '${doc.data()['displayName'] ?? doc.data()['email'] ?? doc.id}',
                          ),
                          subtitle: Text(
                            [
                              if ('${doc.data()['staffTeam'] ?? ''}'.isNotEmpty)
                                '${doc.data()['staffTeam']}',
                              if ('${doc.data()['email'] ?? ''}'.isNotEmpty)
                                '${doc.data()['email']}',
                            ].join(' · '),
                          ),
                          trailing: isSuper
                              ? TextButton(
                                  onPressed: () => _move(
                                    context,
                                    uid: doc.id,
                                    currentDeptId: dept.id,
                                    currentTeamId:
                                        '${doc.data()['staffTeamId'] ?? ''}',
                                  ),
                                  child: const Text('Move'),
                                )
                              : null,
                        ),
                  ],
                );
              },
            ),
          ),
      ],
    );
  }

  Future<void> _seedCatalog(BuildContext context) async {
    try {
      await FirebaseFunctions.instance.httpsCallable('seedOrgCatalog').call();
      if (context.mounted) {
        TopNoticeMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Department catalog seeded.')),
        );
      }
    } on FirebaseFunctionsException catch (e) {
      if (context.mounted) {
        TopNoticeMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message ?? e.code)),
        );
      }
    }
  }

  Future<void> _move(
    BuildContext context, {
    required String uid,
    required String currentDeptId,
    required String currentTeamId,
  }) async {
    var deptId = currentDeptId;
    var teamId = currentTeamId.isEmpty ? null : currentTeamId;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setLocal) {
            final dept = GudGideOrg.departmentById(deptId);
            return AlertDialog(
              title: const Text('Move staff'),
              content: SizedBox(
                width: 360,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<String>(
                      // ignore: deprecated_member_use
                      value: deptId,
                      decoration: const InputDecoration(
                        labelText: 'Department',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        for (final d in GudGideOrg.departments)
                          DropdownMenuItem(value: d.id, child: Text(d.label)),
                      ],
                      onChanged: (id) {
                        setLocal(() {
                          deptId = id ?? deptId;
                          teamId = null;
                        });
                      },
                    ),
                    if (dept != null) ...[
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String?>(
                        // ignore: deprecated_member_use
                        value: teamId,
                        decoration: const InputDecoration(
                          labelText: 'Team',
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('No specific team'),
                          ),
                          for (final t in dept.teams)
                            DropdownMenuItem<String?>(
                              value: t.id,
                              child: Text(t.label),
                            ),
                        ],
                        onChanged: (id) => setLocal(() => teamId = id),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );
    if (ok != true || !context.mounted) return;
    try {
      await FirebaseFunctions.instance
          .httpsCallable('moveStaffOrgPlacement')
          .call({
        'userId': uid,
        'departmentId': deptId,
        'teamId': teamId,
      });
      if (context.mounted) {
        TopNoticeMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Moved (audited).')),
        );
      }
    } on FirebaseFunctionsException catch (e) {
      if (context.mounted) {
        TopNoticeMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message ?? e.code)),
        );
      }
    }
  }
}
