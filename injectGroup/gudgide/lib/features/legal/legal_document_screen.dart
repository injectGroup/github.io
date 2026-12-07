import 'package:material_ui/material_ui.dart';
import 'package:gudgide/features/legal/legal_documents.dart';
import 'package:url_launcher/url_launcher.dart';

enum LegalDocKind { terms, customerProtection, privacy, communityRules }

class LegalDocumentScreen extends StatelessWidget {
  const LegalDocumentScreen({super.key, required this.kind});

  final LegalDocKind kind;

  static Future<void> open(BuildContext context, LegalDocKind kind) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => LegalDocumentScreen(kind: kind)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final doc = switch (kind) {
      LegalDocKind.terms => LegalDocuments.termsAndConditions,
      LegalDocKind.customerProtection => LegalDocuments.customerProtection,
      LegalDocKind.privacy => LegalDocuments.privacyPolicy,
      LegalDocKind.communityRules => LegalDocuments.communityRules,
    };
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: Text(doc.title)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        children: [
          Text(
            'Last updated ${doc.lastUpdated}',
            style: text.labelLarge?.copyWith(
              color: scheme.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            doc.intro,
            style: text.bodyLarge?.copyWith(
              height: 1.5,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Who operates gudgide',
            style: text.titleMedium?.copyWith(
              color: scheme.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          for (final op in doc.operators) ...[
            _OperatorCard(operator: op),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 8),
          for (final section in doc.sections) ...[
            _LegalSectionBlock(section: section),
            const SizedBox(height: 20),
          ],
        ],
      ),
    );
  }
}

class _OperatorCard extends StatelessWidget {
  const _OperatorCard({required this.operator});

  final LegalOperatorCard operator;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outline.withValues(alpha: 0.28)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              operator.corridorLabel.toUpperCase(),
              style: text.labelLarge?.copyWith(
                color: scheme.primary,
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              operator.companyName,
              style: text.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: scheme.onSurface,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              operator.registrationLabel,
              style: text.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              operator.registeredOffice,
              style: text.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.35,
              ),
            ),
            if (operator.verifyLabel != null &&
                operator.verifyUrl != null) ...[
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 32),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () async {
                    final uri = Uri.tryParse(operator.verifyUrl!);
                    if (uri == null) return;
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  },
                  child: Text(operator.verifyLabel!),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _LegalSectionBlock extends StatelessWidget {
  const _LegalSectionBlock({required this.section});

  final LegalSection section;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 3,
              height: 18,
              margin: const EdgeInsets.only(top: 2, right: 10),
              decoration: BoxDecoration(
                color: scheme.primary,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Expanded(
              child: Text(
                section.heading,
                style: text.titleMedium?.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w600,
                  height: 1.3,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (final paragraph in section.paragraphs) ...[
          Text(
            paragraph,
            style: text.bodyMedium?.copyWith(
              height: 1.55,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 8),
        ],
        if (section.bullets.isNotEmpty) ...[
          const SizedBox(height: 2),
          for (final bullet in section.bullets)
            Padding(
              padding: const EdgeInsets.only(bottom: 8, left: 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 7, right: 10),
                    child: Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: scheme.tertiary,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      bullet,
                      style: text.bodyMedium?.copyWith(
                        height: 1.5,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
        for (final paragraph in section.closingParagraphs) ...[
          Text(
            paragraph,
            style: text.bodyMedium?.copyWith(
              height: 1.55,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}
