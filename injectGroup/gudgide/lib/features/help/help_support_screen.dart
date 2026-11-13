import 'package:flutter/material.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/features/legal/legal_document_screen.dart';
import 'package:gudgide/widgets/feedback_sheet.dart';
import 'package:url_launcher/url_launcher.dart';

/// Help centre: FAQ, contact paths, legal, and HITL escalation notes.
class HelpSupportScreen extends StatelessWidget {
  const HelpSupportScreen({super.key, required this.session});

  final SessionState session;

  static Future<void> open(BuildContext context, SessionState session) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => HelpSupportScreen(session: session),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Help & Support'),
        actions: [
          IconButton(
            onPressed: () =>
                showMenuFeedback(context, session, 'Help & Support'),
            icon: const Icon(Icons.rate_review_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Text(
            'How can we help?',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            'gudgide AI shares general GOV.UK facts only. For personalised '
            'immigration advice we escalate to a human adviser.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          Text('FAQ', style: Theme.of(context).textTheme.titleMedium),
          const _FaqTile(
            question: 'Why do I need to verify my identity?',
            answer:
                'Community chat and some Discover features require 100% identity '
                'confirmation so we can protect the community from fraud.',
          ),
          const _FaqTile(
            question: 'What ID do I need?',
            answer:
                'UK: driving licence or passport, phone, and full address (with photos). '
                'Nigeria: NIN, passport, phone, and full address (with photos).',
          ),
          const _FaqTile(
            question: 'Can I change my guide?',
            answer:
                'Yes. Open Settings → Guide to change corridor, pathway, readiness, '
                'or preferred General / Agency companion anytime.',
          ),
          const _FaqTile(
            question: 'How do payments work?',
            answer:
                'UK corridor users pay via Stripe; Nigeria corridor users via Paystack. '
                'Open Profile → Plan for Plus and advisor booking.',
          ),
          const SizedBox(height: 16),
          Text('Contact', style: Theme.of(context).textTheme.titleMedium),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.chat_outlined),
            title: const Text('Message General guide'),
            subtitle: const Text('Use the Chat tab for registration and everyday questions'),
            onTap: () => Navigator.pop(context),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.rate_review_outlined),
            title: const Text('Send feedback to support'),
            onTap: () => showMenuFeedback(context, session, 'Help & Support'),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.mail_outline),
            title: const Text('Email operators'),
            subtitle: const Text('Opens your mail app'),
            onTap: () => launchUrl(
              Uri.parse(
                'mailto:support@gudgide.com?subject=gudgide%20help',
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text('Legal', style: Theme.of(context).textTheme.titleMedium),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Terms and Conditions'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => LegalDocumentScreen.open(context, LegalDocKind.terms),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Customer Protection'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => LegalDocumentScreen.open(
              context,
              LegalDocKind.customerProtection,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            session.corridor == Corridor.nigeria
                ? '${GudGideLegal.ngCompanyName} · RC ${GudGideLegal.ngRcNumber}\n${GudGideLegal.ngRegisteredAddress}'
                : '${GudGideLegal.ukCompanyName} · No. ${GudGideLegal.ukCompanyNumber}\n${GudGideLegal.ukAddress}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _FaqTile extends StatelessWidget {
  const _FaqTile({required this.question, required this.answer});

  final String question;
  final String answer;

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      title: Text(question),
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Text(answer, style: Theme.of(context).textTheme.bodyMedium),
        ),
      ],
    );
  }
}
