import 'package:flutter/material.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/services/admin_access_service.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({
    super.key,
    required this.session,
    this.adminAccess,
  });

  final SessionState session;
  final AdminAccessClient? adminAccess;

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  final invite = TextEditingController();
  late final AdminAccessClient _adminAccess =
      widget.adminAccess ?? AdminAccessService();
  bool _inviteBusy = false;

  @override
  void dispose() {
    invite.dispose();
    super.dispose();
  }

  Future<void> _sendInvite() async {
    final email = invite.text.trim();
    if (email.isEmpty || _inviteBusy) return;
    setState(() => _inviteBusy = true);
    final result =
        await _adminAccess.inviteStaff(widget.session, email: email);
    if (!mounted) return;
    setState(() => _inviteBusy = false);
    if (result.ok) {
      invite.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Invite sent. $email will see Staff / admin in Settings.',
          ),
        ),
      );
    } else if (result.message != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.message!)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    final isSuper = s.roles.contains('superAdmin');
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Admin dashboard', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Text(
          isSuper
              ? 'You are the super admin. Invite staff by email — they will see the Staff / admin switch in Settings.'
              : 'Staff dashboard. Flagged users and feedback land here.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        if (isSuper) ...[
          const SizedBox(height: 16),
          TextField(
            controller: invite,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            decoration: const InputDecoration(
              labelText: 'Invite staff email',
            ),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: _inviteBusy ? null : _sendInvite,
            child: Text(_inviteBusy ? 'Sending…' : 'Send invite'),
          ),
          const SizedBox(height: 16),
          Text('Invites', style: Theme.of(context).textTheme.labelLarge),
          if (s.staffEmails.isEmpty) const Text('No invites yet'),
          ...s.staffEmails.map((e) => ListTile(title: Text(e))),
        ],
        const SizedBox(height: 8),
        Text('Moderation flags', style: Theme.of(context).textTheme.labelLarge),
        if (s.flags.isEmpty) const Text('No flags yet'),
        ...s.flags.map(
          (f) => ListTile(
            title: Text(f.reason),
            subtitle: Text(f.at.toIso8601String()),
          ),
        ),
        const SizedBox(height: 8),
        Text('Feedback inbox', style: Theme.of(context).textTheme.labelLarge),
        if (s.feedback.isEmpty) const Text('No feedback yet'),
        ...s.feedback.map(
          (f) => ListTile(
            title: Text(f.menu),
            subtitle: Text(f.note),
          ),
        ),
      ],
    );
  }
}
