import 'package:flutter/material.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/features/legal/legal_document_screen.dart';

class LegalFooter extends StatelessWidget {
  const LegalFooter({super.key, this.showDocLinks = true});

  final bool showDocLinks;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(
          height: 1.3,
          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(GudGuideLegal.dualEntitySummary, style: style),
          const SizedBox(height: 6),
          Text(
            '${GudGuideLegal.ukCompanyName} · No. ${GudGuideLegal.ukCompanyNumber} · ${GudGuideLegal.ukAddress}',
            style: style,
          ),
          const SizedBox(height: 4),
          Text(
            '${GudGuideLegal.ngCompanyName} · RC ${GudGuideLegal.ngRcNumber} · ${GudGuideLegal.ngRegisteredAddress}',
            style: style,
          ),
          if (showDocLinks) ...[
            const SizedBox(height: 8),
            Wrap(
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
              ],
            ),
          ],
        ],
      ),
    );
  }
}
