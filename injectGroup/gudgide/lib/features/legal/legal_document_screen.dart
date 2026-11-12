import 'package:flutter/material.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/features/legal/legal_documents.dart';
import 'package:gudgide/widgets/legal_footer.dart';

enum LegalDocKind { terms, customerProtection }

class LegalDocumentScreen extends StatelessWidget {
  const LegalDocumentScreen({super.key, required this.kind});

  final LegalDocKind kind;

  static Future<void> open(BuildContext context, LegalDocKind kind) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LegalDocumentScreen(kind: kind),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = kind == LegalDocKind.terms
        ? 'Terms and Conditions'
        : 'Customer Protection';
    final body = kind == LegalDocKind.terms
        ? LegalDocuments.termsAndConditions
        : LegalDocuments.customerProtection;

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Text(
            GudGuideLegal.dualEntitySummary,
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: 12),
          SelectableText(
            body,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.4),
          ),
          const SizedBox(height: 16),
          const LegalFooter(),
        ],
      ),
    );
  }
}
