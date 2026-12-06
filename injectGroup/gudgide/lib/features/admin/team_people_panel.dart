import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/admin_privileges.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/admin/staff_profile_screen.dart';
import 'package:gudgide/services/admin_access_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';

/// People directory linking employment + privileges (Organization hub).
class TeamPeoplePanel extends StatelessWidget {
  const TeamPeoplePanel({
    super.key,
    required this.session,
    this.adminAccess,
    this.onOpenPrivileges,
  });

  final SessionState session;
  final AdminAccessClient? adminAccess;
  final VoidCallback? onOpenPrivileges;

  @override
  Widget build(BuildContext context) {
    final admin = adminAccess ?? AdminAccessService();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionIntro(
          title: 'People',
          child: Text(
            'Staff directory with department and privilege summary. '
            'Use Move on Live Departments to reassign; Privileges for access packs.',
            style: GudGideChromeText.description(context),
          ),
        ),
        if (onOpenPrivileges != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: onOpenPrivileges,
                child: const Text('Open Privileges'),
              ),
            ),
          ),
        AppSectionCard(
          title: 'Staff directory',
          child: StreamBuilder<List<StaffPrivilegeRow>>(
            stream: admin.watchStaffMembers(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Text('Could not load people: ${snapshot.error}');
              }
              if (!snapshot.hasData) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final rows = snapshot.data!;
              if (rows.isEmpty) {
                return const Text('No staff accounts yet.');
              }
              return Column(
                children: [
                  for (final row in rows)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: Text(row.displayName),
                      subtitle: Text(
                        [
                          if (row.email.isNotEmpty) row.email,
                          if (row.departmentLabel.isNotEmpty)
                            row.departmentLabel,
                          if (row.teamLabel.isNotEmpty) row.teamLabel,
                          '${row.privileges.length} privilege'
                              '${row.privileges.length == 1 ? '' : 's'}',
                          if (row.privileges.isNotEmpty)
                            row.privileges
                                .map(AdminPrivilege.label)
                                .take(3)
                                .join(', '),
                        ].join(' · '),
                      ),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => StaffProfileScreen(
                              session: session,
                              subjectUid: row.uid,
                            ),
                          ),
                        );
                      },
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}
