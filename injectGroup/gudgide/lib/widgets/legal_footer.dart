import 'package:flutter/material.dart';
import 'package:gudgide/features/legal/legal_document_screen.dart';

/// Compact Terms / Customer Protection links for surfaces that lack those
/// entries elsewhere. Company trading / operator identity lives in legal docs
/// and help/support — not repeated here.
class LegalFooter extends StatelessWidget {
  const LegalFooter({super.key, this.showDocLinks = true});

  final bool showDocLinks;

  @override
  Widget build(BuildContext context) {
    if (!showDocLinks) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          TextButton(
            onPressed: () =>
                LegalDocumentScreen.open(context, LegalDocKind.terms),
            child: const Text('Terms and Conditions'),
          ),
          TextButton(
            onPressed: () => LegalDocumentScreen.open(
              context,
              LegalDocKind.customerProtection,
            ),
            child: const Text('Customer Protection'),
          ),
          TextButton(
            onPressed: () =>
                LegalDocumentScreen.open(context, LegalDocKind.privacy),
            child: const Text('Privacy Policy'),
          ),
          TextButton(
            onPressed: () =>
                LegalDocumentScreen.open(context, LegalDocKind.communityRules),
            child: const Text('Community Rules'),
          ),
        ],
      ),
    );
  }
}
