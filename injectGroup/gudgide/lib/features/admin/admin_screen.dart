import 'package:gudgide/core/input_validators.dart';
import 'package:gudgide/widgets/top_notice.dart';
import 'package:gudgide/widgets/validated_text_field.dart';
import 'package:flutter/material.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/features/admin/deletion_requests_panel.dart';
import 'package:gudgide/features/admin/keyword_analytics_panel.dart';
import 'package:gudgide/features/admin/knowledge_library_panel.dart';
import 'package:gudgide/features/admin/knowledge_review_panel.dart';
import 'package:gudgide/features/admin/member_reports_panel.dart';
import 'package:gudgide/features/admin/partners_panel.dart';
import 'package:gudgide/features/admin/relocation_profiles_panel.dart';
import 'package:gudgide/features/admin/topic_research_panel.dart';
import 'package:gudgide/services/admin_access_service.dart';
import 'package:gudgide/services/feedback_service.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({
    super.key,
    required this.session,
    this.adminAccess,
    this.feedbackService,
  });

  final SessionState session;
  final AdminAccessClient? adminAccess;
  final FeedbackService? feedbackService;

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  final invite = TextEditingController();
  late final AdminAccessClient _adminAccess =
      widget.adminAccess ?? AdminAccessService();
  late final FeedbackService _feedback =
      widget.feedbackService ?? FeedbackService();
  bool _inviteBusy = false;

  @override
  void dispose() {
    invite.dispose();
    super.dispose();
  }

  Future<void> _sendInvite() async {
    final email = InputValidators.normalizeEmail(invite.text);
    if (!InputValidators.email(email).isOk || _inviteBusy) return;
    setState(() => _inviteBusy = true);
    final result =
        await _adminAccess.inviteStaff(widget.session, email: email);
    if (!mounted) return;
    setState(() => _inviteBusy = false);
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
        const SizedBox(height: 16),
        const DeletionRequestsPanel(),
        if (isSuper) ...[
          const SizedBox(height: 16),
          ValidatedTextField(
            controller: invite,
            label: 'Invite staff email',
            validator: InputValidators.email,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            autofillHints: const [AutofillHints.email],
            textInputAction: TextInputAction.send,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _sendInvite(),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: _inviteBusy || !InputValidators.email(invite.text).isOk
                ? null
                : _sendInvite,
            child: Text(_inviteBusy ? 'Sending…' : 'Send invite'),
          ),
          const SizedBox(height: 16),
          Text('Invites', style: Theme.of(context).textTheme.labelLarge),
          if (s.staffEmails.isEmpty) const Text('No invites yet'),
          ...s.staffEmails.map((e) => ListTile(title: Text(e))),
        ],
        const SizedBox(height: 24),
        const KnowledgeReviewPanel(),
        const SizedBox(height: 24),
        const TopicResearchPanel(),
        const SizedBox(height: 24),
        const KnowledgeLibraryPanel(),
        const SizedBox(height: 24),
        PartnersPanel(isSuperAdmin: isSuper),
        const SizedBox(height: 8),
        const MemberReportsPanel(),
        const SizedBox(height: 24),
        const KeywordAnalyticsPanel(),
        const SizedBox(height: 24),
        const RelocationProfilesPanel(),
        const SizedBox(height: 24),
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
        const SizedBox(height: 4),
        Text(
          'Live inbox · also emailed to team@gudgide.com',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        StreamBuilder<List<StaffFeedbackEntry>>(
          stream: _feedback.watchInbox(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Could not load inbox: ${snapshot.error}',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              );
            }
            if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData) {
              return const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final items = snapshot.data ?? const <StaffFeedbackEntry>[];
            if (items.isEmpty) {
              // Why: show device-local submissions if remote inbox is empty.
              if (s.feedback.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text('No feedback yet'),
                );
              }
              return Column(
                children: s.feedback
                    .map(
                      (f) => ListTile(
                        title: Text('${f.menu} · ${f.kind}'),
                        subtitle: Text(f.note),
                      ),
                    )
                    .toList(),
              );
            }
            return Column(
              children: items
                  .map(
                    (f) => ListTile(
                      title: Text('${f.menu} · ${f.kind.replaceAll('_', ' ')}'),
                      subtitle: Text(
                        [
                          if (f.userSummary.isNotEmpty) f.userSummary,
                          f.note,
                          if (f.screenshotUrls.isNotEmpty)
                            'Screenshots:\n${f.screenshotUrls.join('\n')}',
                          if (f.createdAt != null)
                            f.createdAt!.toIso8601String(),
                        ].join('\n'),
                      ),
                      isThreeLine: true,
                    ),
                  )
                  .toList(),
            );
          },
        ),
      ],
    );
  }
}
