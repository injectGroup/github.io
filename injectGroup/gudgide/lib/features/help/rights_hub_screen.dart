import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/features/help/rights_request_screen.dart';
import 'package:gudgide/features/legal/legal_document_screen.dart';
import 'package:gudgide/features/settings/delete_account_screen.dart';
import 'package:gudgide/widgets/app_section_card.dart';

/// Member hub for UK GDPR / NDPA rights (Help → Your data & rights).
class RightsHubScreen extends StatelessWidget {
  const RightsHubScreen({super.key, required this.session});

  final SessionState session;

  static Future<void> open(BuildContext context, SessionState session) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RightsHubScreen(session: session),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Your data & rights')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          const AppSectionIntro(
            title: 'Your rights',
            child: Text(
              'You can ask for a copy of your data, a correction, erasure, '
              'restriction, portability, or to object to some uses. You can '
              'also ask a person to review a strike, restriction, or ban. '
              'We aim to reply within one month.',
            ),
          ),
          const SizedBox(height: 12),
          AppSectionCard(
            title: 'Make a request',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Open a rights request'),
                  subtitle: const Text(
                    'Access, portability, correction, restriction, objection, '
                    'automated-decision review, or complaint',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => RightsRequestScreen.open(context, session),
                ),
                const Divider(height: 1),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Delete my account'),
                  subtitle: const Text(
                    '30-day cooling-off, then anonymization. Opens Settings flow.',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () =>
                      DeleteAccountScreen.open(context, session: session),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          AppSectionCard(
            title: 'Policies',
            child: Column(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Privacy Policy'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () =>
                      LegalDocumentScreen.open(context, LegalDocKind.privacy),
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
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Regulators: ICO (ico.org.uk) · NDPC (ndpc.gov.ng). '
            'You do not have to use our process first.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
