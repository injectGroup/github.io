import 'package:flutter/material.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/features/coach_marks/coach_tour.dart';
import 'package:gudgide/features/legal/legal_document_screen.dart';
import 'package:gudgide/widgets/feedback_screen.dart';

/// Help centre: FAQ, contact paths, and Legal category.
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
    final scheme = Theme.of(context).colorScheme;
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
          const SizedBox(height: 20),
          _HelpCategory(
            title: 'Getting started',
            scheme: scheme,
            child: Column(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.tour_outlined),
                  title: const Text('Take a tour'),
                  subtitle: const Text('See what each tab is for'),
                  onTap: () => startCoachTourFromHelp(context),
                ),
              ],
            ),
          ),
          _HelpCategory(
            title: 'FAQ',
            scheme: scheme,
            child: const Column(
              children: [
                _FaqTile(
                  question: 'Why do I need to verify my identity?',
                  answer:
                      'Community chat and some Discover features require 100% identity '
                      'confirmation so we can protect the community from fraud. '
                      'Finish phone, address, and ID documents on Profile.',
                ),
                _FaqTile(
                  question: 'What ID do I need?',
                  answer:
                      'UK: driving licence or passport, phone, and full address (with photos). '
                      'Nigeria: NIN, passport, phone, and full address (with photos).',
                ),
                _FaqTile(
                  question: 'Can I change my guide settings?',
                  answer:
                      'Yes. Open Settings to change corridor, pathway, journey pin, '
                      'and readiness anytime. Chat uses the AI team plus community — '
                      'no need to pick a preferred companion.',
                ),
                _FaqTile(
                  question: 'How do payments work?',
                  answer:
                      'Prices follow your corridor (UK GBP or Nigeria NGN). '
                      'Open Profile → Plan for Plus and advisor booking.',
                ),
              ],
            ),
          ),
          _HelpCategory(
            title: 'Contact',
            scheme: scheme,
            child: Column(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.chat_outlined),
                  title: const Text('Open Chat'),
                  subtitle: const Text(
                    'Ask the AI team and community after Profile registration',
                  ),
                  onTap: () => Navigator.pop(context),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.rate_review_outlined),
                  title: const Text('Send feedback to support'),
                  onTap: () =>
                      showMenuFeedback(context, session, 'Help & Support'),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.mail_outline),
                  title: const Text('Email operators'),
                  subtitle: const Text(
                    'Sends to team@gudgide.com and the staff dashboard',
                  ),
                  onTap: () => showMenuFeedback(
                    context,
                    session,
                    'Help & Support',
                    kind: 'email_operators',
                  ),
                ),
              ],
            ),
          ),
          _HelpCategory(
            title: 'Legal',
            scheme: scheme,
            child: Column(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.description_outlined),
                  title: const Text('Terms and Conditions'),
                  subtitle: const Text('How we operate the gudgide service'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () =>
                      LegalDocumentScreen.open(context, LegalDocKind.terms),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.verified_user_outlined),
                  title: const Text('Customer Protection'),
                  subtitle: const Text(
                    'Safeguards, complaints, and your rights',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => LegalDocumentScreen.open(
                    context,
                    LegalDocKind.customerProtection,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HelpCategory extends StatelessWidget {
  const _HelpCategory({
    required this.title,
    required this.scheme,
    required this.child,
  });

  final String title;
  final ColorScheme scheme;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: scheme.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 4),
              child,
            ],
          ),
        ),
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
      tilePadding: EdgeInsets.zero,
      title: Text(question),
      childrenPadding: const EdgeInsets.fromLTRB(0, 0, 0, 12),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Text(answer, style: Theme.of(context).textTheme.bodyMedium),
        ),
      ],
    );
  }
}
