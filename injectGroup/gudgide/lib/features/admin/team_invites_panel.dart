import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/admin_privileges.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/input_validators.dart';
import 'package:gudgide/core/org_departments.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/services/admin_access_service.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/top_notice.dart';
import 'package:gudgide/widgets/validated_text_field.dart';

/// SuperAdmin Team tab: invite staff, unified invite list, revoke.
class TeamInvitesPanel extends StatefulWidget {
  const TeamInvitesPanel({
    super.key,
    required this.session,
    this.adminAccess,
  });

  final SessionState session;
  final AdminAccessClient? adminAccess;

  @override
  State<TeamInvitesPanel> createState() => _TeamInvitesPanelState();
}

class _TeamInvitesPanelState extends State<TeamInvitesPanel> {
  final invite = TextEditingController();
  late final AdminAccessClient _admin =
      widget.adminAccess ?? AdminAccessService();
  bool _busy = false;
  String? _departmentId;
  String? _teamId;

  @override
  void dispose() {
    invite.dispose();
    super.dispose();
  }

  OrgDepartment? get _department => GudGideOrg.departmentById(_departmentId);

  Future<void> _send() async {
    final email = InputValidators.normalizeEmail(invite.text);
    if (!InputValidators.email(email).isOk || _busy) return;
    final deptId = _departmentId;
    if (deptId == null || GudGideOrg.departmentById(deptId) == null) {
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pick a department before inviting.')),
      );
      return;
    }
    setState(() => _busy = true);
    final result = await _admin.inviteStaff(
      widget.session,
      email: email,
      departmentId: deptId,
      teamId: _teamId,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (result.ok) {
      invite.clear();
      TopNoticeMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.message ??
                'Invite sent. $email will see Staff / admin in Settings.',
          ),
        ),
      );
    } else if (result.message != null) {
      TopNoticeMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.message!)),
      );
    }
  }

  Future<void> _revoke(AdminInviteRecord row) async {
    final result =
        await _admin.revokeInvite(widget.session, email: row.email);
    if (!mounted) return;
    TopNoticeMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.ok
              ? 'Revoked ${row.email}'
              : (result.message ?? 'Revoke failed'),
        ),
      ),
    );
  }

  Future<void> _resend(AdminInviteRecord row) async {
    final result =
        await _admin.resendInvite(widget.session, email: row.email);
    if (!mounted) return;
    TopNoticeMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.ok
              ? (result.message ?? 'Invite resent')
              : (result.message ?? 'Resend failed'),
        ),
      ),
    );
  }

  String _fmt(DateTime? d) {
    if (d == null) return '—';
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '${d.year}-$m-$day';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isSuper = widget.session.roles.contains('superAdmin');
    final dept = _department;
    final canSend = !_busy &&
        InputValidators.email(invite.text).isOk &&
        dept != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionIntro(
          title: 'Team access',
          child: Text(
            isSuper
                ? 'Invite staff by email into a department (and optional team). '
                    'They receive an email and accept from Settings → Staff / admin. '
                    'The suggested privilege pack applies on accept. Partner invites '
                    'also appear here when sent from Partners CRM.'
                : 'Staff can view this console; only the super admin manages invites.',
          ),
        ),
        if (isSuper)
          AppSectionCard(
            title: 'Invite staff',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ValidatedTextField(
                  controller: invite,
                  label: 'Invite staff email',
                  validator: InputValidators.email,
                  keyboardType: TextInputType.emailAddress,
                  autocorrect: false,
                  autofillHints: const [AutofillHints.email],
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  // ignore: deprecated_member_use — value until Flutter migrates all call sites
                  value: _departmentId,
                  decoration: const InputDecoration(
                    labelText: 'Department',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final d in GudGideOrg.departments)
                      DropdownMenuItem(
                        value: d.id,
                        child: Text(d.label),
                      ),
                  ],
                  onChanged: (id) {
                    setState(() {
                      _departmentId = id;
                      _teamId = null;
                    });
                  },
                ),
                if (dept != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    [
                      dept.owns,
                      'Admin: ${dept.adminSurface}',
                      if (dept.suggestedPrivilegePackId != null)
                        'Pack on accept: ${AdminPrivilegePacks.byId(dept.suggestedPrivilegePackId!)?.label ?? dept.suggestedPrivilegePackId}',
                    ].join(' · '),
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String?>(
                    // ignore: deprecated_member_use
                    value: _teamId,
                    decoration: const InputDecoration(
                      labelText: 'Team (optional)',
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
                    onChanged: (id) => setState(() => _teamId = id),
                  ),
                ],
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: canSend ? _send : null,
                  child: Text(_busy ? 'Sending…' : 'Send invite'),
                ),
              ],
            ),
          ),
        AppSectionCard(
          title: 'Invites',
          child: StreamBuilder<List<AdminInviteRecord>>(
            stream: _admin.watchInvites(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Text(
                  'Could not load invites (super admin only): ${snapshot.error}',
                  style: theme.textTheme.bodyMedium,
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
                return const Text('No invites yet');
              }
              return Column(
                children: [
                  for (final row in rows)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(row.email),
                      subtitle: Text(
                        [
                          row.role,
                          row.statusLabel,
                          if ((row.departmentLabel ?? '').isNotEmpty)
                            row.departmentLabel!,
                          if ((row.teamLabel ?? '').isNotEmpty) row.teamLabel!,
                          if ((row.suggestedPrivilegePackId ?? '').isNotEmpty)
                            'pack ${row.suggestedPrivilegePackId}',
                          if (row.partnerId != null)
                            'partner ${row.partnerId}',
                          'created ${_fmt(row.createdAt)}',
                          if (row.expiresAt != null && !row.isAccepted)
                            'expires ${_fmt(row.expiresAt)}',
                          if (row.acceptedAt != null)
                            'accepted ${_fmt(row.acceptedAt)}',
                        ].join(' · '),
                      ),
                      trailing: isSuper && !row.isAccepted
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'Resend',
                                  onPressed: () => _resend(row),
                                  icon: const AppIcon(GudgideIcon.refresh),
                                ),
                                IconButton(
                                  tooltip: 'Revoke',
                                  onPressed: () => _revoke(row),
                                  icon: const AppIcon(GudgideIcon.delete),
                                ),
                              ],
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
}
