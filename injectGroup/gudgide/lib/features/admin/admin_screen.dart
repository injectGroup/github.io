import 'package:flutter/material.dart';
import 'package:gudgide/core/session_state.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key, required this.session});

  final SessionState session;

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  final invite = TextEditingController();

  @override
  void dispose() {
    invite.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Admin dashboard', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Text(
          'Super-admin can invite staff and partners. Flagged users and feedback land here.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 16),
        TextField(
          controller: invite,
          decoration: const InputDecoration(
            labelText: 'Invite staff / partner email',
          ),
        ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: () {
            final email = invite.text.trim();
            if (email.isEmpty) return;
            s.inviteStaff(email);
            invite.clear();
          },
          child: const Text('Send invite'),
        ),
        const SizedBox(height: 16),
        Text('Invites', style: Theme.of(context).textTheme.labelLarge),
        ...s.staffEmails.map((e) => ListTile(title: Text(e))),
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
