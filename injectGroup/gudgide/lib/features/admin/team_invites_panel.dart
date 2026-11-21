import 'package:flutter/material.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/core/input_validators.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/services/admin_access_service.dart';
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

  @override
  void dispose() {
    invite.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final email = InputValidators.normalizeEmail(invite.text);
    if (!InputValidators.email(email).isOk || _busy) return;
    setState(() => _busy = true);
    final result = await _admin.inviteStaff(widget.session, email: email);
    if (!mounted) return;
    setState(() => _busy = false);
    if (result.ok) {
      invite.clear();
      TopNoticeMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionIntro(
          title: 'Team access',
          child: Text(
            isSuper
                ? 'You are the super admin. Invite staff by email — they see '
                    'the Staff / admin switch in Settings. Partner invites also '
                    'appear here when sent from Partners CRM.'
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
                  textInputAction: TextInputAction.send,
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => _send(),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed:
                      _busy || !InputValidators.email(invite.text).isOk
                          ? null
                          : _send,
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
                          if (row.partnerId != null)
                            'partner ${row.partnerId}',
                          'created ${_fmt(row.createdAt)}',
                          row.acceptedAt != null
                              ? 'accepted ${_fmt(row.acceptedAt)}'
                              : 'pending',
                        ].join(' · '),
                      ),
                      trailing: isSuper
                          ? IconButton(
                              tooltip: 'Revoke',
                              onPressed: () => _revoke(row),
                              icon: const AppIcon(GudgideIcon.delete),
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
