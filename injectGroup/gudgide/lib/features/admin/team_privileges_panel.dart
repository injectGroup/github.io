import 'package:flutter/material.dart';
import 'package:gudgide/core/admin_privileges.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/admin/staff_profile_screen.dart';
import 'package:gudgide/services/admin_access_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// Super-admin editor: assign / unassign Admin module privileges on staff.
class TeamPrivilegesPanel extends StatelessWidget {
  const TeamPrivilegesPanel({
    super.key,
    required this.session,
    this.adminAccess,
  });

  final SessionState session;
  final AdminAccessClient? adminAccess;

  @override
  Widget build(BuildContext context) {
    final isSuper = session.roles.contains('superAdmin');
    final admin = adminAccess ?? AdminAccessService();
    if (!isSuper) {
      return AppSectionCard(
        title: 'Staff privileges',
        child: Text(
          'Only the super admin can assign Admin module access.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionIntro(
          title: 'Staff privileges',
          child: Text(
            'Grant or revoke access to key Admin areas. Ops tools, member '
            'reinstate, and invite/revoke stay super-admin only. Customer '
            'personal details require an explicit PII grant.',
            style: GudGideChromeText.description(context),
          ),
        ),
        AppSectionCard(
          title: 'Staff accounts',
          child: StreamBuilder<List<StaffPrivilegeRow>>(
            stream: admin.watchStaffMembers(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Text(
                  'Could not load staff: ${snapshot.error}',
                  style: Theme.of(context).textTheme.bodyMedium,
                );
              }
              if (!snapshot.hasData) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final rows = snapshot.data!;
              if (rows.isEmpty) {
                return const Text(
                  'No staff accounts yet. Invite someone above, then assign '
                  'privileges after they accept.',
                );
              }
              return Column(
                children: [
                  for (final row in rows)
                    _StaffPrivilegeTile(
                      row: row,
                      session: session,
                      adminAccess: admin,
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

class _StaffPrivilegeTile extends StatefulWidget {
  const _StaffPrivilegeTile({
    required this.row,
    required this.session,
    required this.adminAccess,
  });

  final StaffPrivilegeRow row;
  final SessionState session;
  final AdminAccessClient adminAccess;

  @override
  State<_StaffPrivilegeTile> createState() => _StaffPrivilegeTileState();
}

class _StaffPrivilegeTileState extends State<_StaffPrivilegeTile> {
  late Set<String> _selected;
  bool _busy = false;
  bool _expanded = false;

  @override
  void initState() {
    super.initState();
    _selected = widget.row.privileges.toSet();
  }

  @override
  void didUpdateWidget(covariant _StaffPrivilegeTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.row.uid != widget.row.uid ||
        oldWidget.row.privileges.join() != widget.row.privileges.join()) {
      _selected = widget.row.privileges.toSet();
    }
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    final result = await widget.adminAccess.setStaffPrivileges(
      widget.session,
      userId: widget.row.uid,
      privileges: _selected.toList(),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    TopNoticeMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.ok
              ? 'Updated privileges for ${widget.row.displayName}'
              : (result.message ?? 'Update failed'),
        ),
      ),
    );
  }

  void _toggle(String id, bool on) {
    setState(() {
      if (on) {
        _selected.add(id);
      } else {
        _selected.remove(id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final granted = _selected.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(widget.row.displayName),
          subtitle: Text(
            [
              if (widget.row.email.isNotEmpty) widget.row.email,
              '$granted privilege${granted == 1 ? '' : 's'}',
            ].join(' · '),
          ),
          trailing: Wrap(
            spacing: 4,
            children: [
              TextButton(
                onPressed: () => StaffProfileScreen.open(
                  context,
                  session: widget.session,
                  subjectUid: widget.row.uid,
                ),
                child: const Text('Staff ID'),
              ),
              TextButton(
                onPressed: () => setState(() => _expanded = !_expanded),
                child: Text(_expanded ? 'Hide' : 'Edit'),
              ),
            ],
          ),
        ),
        if (_expanded) ...[
          for (final id in AdminPrivilege.assignable)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(AdminPrivilege.label(id)),
              subtitle: Text(
                AdminPrivilege.blurb(id),
                style: theme.textTheme.bodySmall,
              ),
              value: _selected.contains(id),
              onChanged: _busy ? null : (v) => _toggle(id, v),
            ),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: _busy ? null : _save,
              child: Text(_busy ? 'Saving…' : 'Save privileges'),
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => StaffProfileScreen.open(
                context,
                session: widget.session,
                subjectUid: widget.row.uid,
              ),
              child: const Text('Open Staff ID · roles & stats'),
            ),
          ),
          const Divider(height: 24),
        ],
      ],
    );
  }
}
