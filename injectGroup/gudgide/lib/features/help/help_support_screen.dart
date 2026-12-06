import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/core/app_nav_catalog.dart';
import 'package:gudgide/core/app_nav_scope.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/features/coach_marks/coach_tour.dart';
import 'package:gudgide/features/help/rights_hub_screen.dart';
import 'package:gudgide/features/legal/legal_document_screen.dart';
import 'package:gudgide/widgets/feedback_screen.dart';

/// Help centre: product tutorial, FAQ, contact paths, and Legal.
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
            icon: const AppIcon(GudgideIcon.feedback),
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
            'This guide explains every main menu in gudgide — what it is for, '
            'why we built it, and how to use it. The AI guide can also send you '
            'straight to a section with an “Open in gudgide” chip.\n\n'
            'gudgide AI shares general GOV.UK facts only. For personalised '
            'immigration advice, use an adviser regulated by the Immigration '
            'Advice Authority.',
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
                  leading: const AppIcon(GudgideIcon.explore),
                  title: const Text('Take a tour'),
                  subtitle: const Text(
                    'Quick spotlight walkthrough of each home tab',
                  ),
                  onTap: () => startCoachTourFromHelp(context),
                ),
              ],
            ),
          ),
          _HelpCategory(
            title: 'How gudgide works',
            scheme: scheme,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Tap Open to jump to that place. Expand a topic to read why '
                  'it exists and how to use it.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                for (final menu in AppNavCatalog.menus) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 12, bottom: 4),
                    child: Text(
                      menu,
                      style: Theme.of(context).textTheme.titleSmall
                          ?.copyWith(color: scheme.primary),
                    ),
                  ),
                  for (final entry in AppNavCatalog.forMenu(menu))
                    _TutorialTile(entry: entry),
                ],
              ],
            ),
          ),
          _HelpCategory(
            title: 'Your data & rights',
            scheme: scheme,
            child: Column(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const AppIcon(GudgideIcon.verifiedUser),
                  title: const Text('Your data & rights'),
                  subtitle: const Text(
                    'Copy of your data, correction, erasure, restriction, appeals',
                  ),
                  trailing: const AppIcon(GudgideIcon.chevronRight),
                  onTap: () => RightsHubScreen.open(context, session),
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
                      'Yes. Open Settings to change corridor, pathway, Journey pin, '
                      'and readiness any time. Chat uses the AI team plus community — '
                      'you do not need to pick a preferred companion.',
                ),
                _FaqTile(
                  question: 'How do payments work?',
                  answer:
                      'Prices follow your corridor (UK GBP or Nigeria NGN). '
                      'Open Profile → Plan to compare Free and Plus.',
                ),
                _FaqTile(
                  question: 'Is gudgide a subscription?',
                  answer:
                      'Yes. Using gudgide is on a subscription basis. Every account '
                      'has a plan: Free, or gudgide Plus (paid monthly). Plus renews '
                      'every month until you cancel. We show the price and renewal '
                      'before you subscribe.',
                ),
                _FaqTile(
                  question: 'How do I cancel or get a refund?',
                  answer:
                      'Cancel any time from Profile → Plan or through in-app support. '
                      'You keep paid features until the end of the period you paid for. '
                      'App Store purchases follow Apple\'s '
                      'refund policy, and your statutory rights are not affected. '
                      'If you were charged by '
                      'mistake, twice, or after cancelling, we refund that charge in '
                      'full. Details are in Legal → Customer Protection, section 7.',
                ),
                _FaqTile(
                  question: 'What data does gudgide keep about me?',
                  answer:
                      'Your account and profile, the identity details you confirm, '
                      'your chat messages, Workspace notes, and Journey answers, plus '
                      'payment records and security signals such as your IP address. '
                      'We never sell your data or use it for advertising. Legal → '
                      'Privacy Policy lists everything, who sees it, and how long we '
                      'keep it.',
                ),
                _FaqTile(
                  question: 'How do I delete my account?',
                  answer:
                      'Open Settings → Delete account and confirm with your password. '
                      'You have 30 days to change your mind: sign in again and the '
                      'deletion is cancelled. After that your profile, identity '
                      'details, and files are erased and your chat messages stay '
                      'without your name. Ban records and payment records are kept as '
                      'the Privacy Policy explains.',
                ),
                _FaqTile(
                  question: 'How am I protected as a customer?',
                  answer:
                      'gudgide is operated by Recapture Me Ltd (UK), with RECAPTURE LTD '
                      '(Nigeria) supporting Nigeria customers. You can verify both '
                      'registrations. Prices are shown before you pay, '
                      'job seekers are never charged for placement, AI answers are '
                      'general information only, and strikes or bans can be reviewed '
                      'by a different member of staff. Legal → Customer Protection '
                      'has the full list.',
                ),
                _FaqTile(
                  question: 'What are my rights in the UK?',
                  answer:
                      'You have the right to services that are as described and of '
                      'satisfactory quality (Consumer Rights Act 2015), a 14-day right '
                      'to cancel a new online subscription (Consumer Contracts '
                      'Regulations 2013), and data-protection rights to access, '
                      'correct, erase, restrict, move, and object (UK GDPR). You can '
                      'complain to the Information Commissioner’s Office (ico.org.uk) '
                      'about how your data is used, and get free advice from '
                      'Citizens Advice.',
                ),
                _FaqTile(
                  question: 'What are my rights in Nigeria?',
                  answer:
                      'You are protected against misleading claims, unfair contract '
                      'terms, and poor-quality services, and you have the right to a '
                      'fair remedy (Federal Competition and Consumer Protection Act '
                      '2018). You also have data-protection rights to access, correct, '
                      'erase, restrict, move, and object (Nigeria Data Protection Act '
                      '2023). You can complain to the FCCPC (fccpc.gov.ng) about a '
                      'consumer issue and to the NDPC (ndpc.gov.ng) about your data.',
                ),
                _FaqTile(
                  question: 'How do I report a problem or report gudgide?',
                  answer:
                      'First, use in-app chat or Send feedback to support below. If '
                      'you are not happy with the answer, ask for a review and a '
                      'different member of staff will look at it. You can also go to '
                      'a regulator at any time without using our process first: in '
                      'the UK, Citizens Advice, the ICO, or the Immigration Advice '
                      'Authority; in Nigeria, the FCCPC or the NDPC. Report scams to '
                      'the police, or in Nigeria to the EFCC. See Legal → Customer '
                      'Protection, sections 10 and 11.',
                ),
                _FaqTile(
                  question: 'Where can I get urgent help outside gudgide?',
                  answer:
                      'Modern Slavery Helpline 08000 121 700 · Migrant Help 0808 8010 503 · '
                      'National Domestic Abuse Helpline 0808 2000 247 · Samaritans 116 123 · '
                      'Shout: text SHOUT to 85258. If you are in immediate danger, call the emergency services.',
                ),
                _FaqTile(
                  question: 'Is GP or NHS information medical advice?',
                  answer:
                      'No. Links and Journey steps about GP registration or NHS services '
                      'are general public information only. They are not a diagnosis or '
                      'treatment. Speak to a qualified clinician for medical advice.',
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
                  leading: const AppIcon(GudgideIcon.chat),
                  title: const Text('Open Chat'),
                  subtitle: const Text(
                    'Ask the AI team and community after Profile registration',
                  ),
                  onTap: () => openAppNavTarget(context, 'chat.home'),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const AppIcon(GudgideIcon.feedback),
                  title: const Text('Send feedback to support'),
                  onTap: () =>
                      showMenuFeedback(context, session, 'Help & Support'),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const AppIcon(GudgideIcon.mail),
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
                  leading: const AppIcon(GudgideIcon.description),
                  title: const Text('Terms and Conditions'),
                  subtitle: const Text('How we operate the gudgide service'),
                  trailing: const AppIcon(GudgideIcon.chevronRight),
                  onTap: () =>
                      LegalDocumentScreen.open(context, LegalDocKind.terms),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const AppIcon(GudgideIcon.verifiedUser),
                  title: const Text('Customer Protection'),
                  subtitle: const Text(
                    'Safeguards, UK and Nigeria rights, subscriptions, and reporting',
                  ),
                  trailing: const AppIcon(GudgideIcon.chevronRight),
                  onTap: () => LegalDocumentScreen.open(
                    context,
                    LegalDocKind.customerProtection,
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const AppIcon(GudgideIcon.lock),
                  title: const Text('Privacy Policy'),
                  subtitle: const Text(
                    'What we collect, who sees it, and deleting your account',
                  ),
                  trailing: const AppIcon(GudgideIcon.chevronRight),
                  onTap: () =>
                      LegalDocumentScreen.open(context, LegalDocKind.privacy),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const AppIcon(GudgideIcon.forum),
                  title: const Text('Community Rules'),
                  subtitle: const Text('What is allowed, strikes, and appeals'),
                  trailing: const AppIcon(GudgideIcon.chevronRight),
                  onTap: () => LegalDocumentScreen.open(
                    context,
                    LegalDocKind.communityRules,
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

class _TutorialTile extends StatelessWidget {
  const _TutorialTile({required this.entry});

  final AppNavEntry entry;

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.fromLTRB(0, 0, 0, 12),
      title: Text(entry.title),
      subtitle: Text(
        entry.whyItExists,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.bodySmall,
      ),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Why it exists',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 4),
              Text(entry.whyItExists),
              const SizedBox(height: 12),
              Text(
                'How to use it',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 4),
              Text(entry.howToUse),
              if (entry.tip != null) ...[
                const SizedBox(height: 12),
                Text('Tip', style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: 4),
                Text(entry.tip!),
              ],
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.tonalIcon(
                  onPressed: () => openAppNavTarget(context, entry.id),
                  icon: const AppIcon(GudgideIcon.openInNew, size: 18),
                  label: Text('Open ${entry.title}'),
                ),
              ),
            ],
          ),
        ),
      ],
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
