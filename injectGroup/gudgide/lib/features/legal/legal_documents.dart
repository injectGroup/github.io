import 'package:gudgide/core/constants.dart';

/// Structured legal copy for themed rendering (not raw markdown).
///
/// Why: public Terms / Customer Protection must read like product legal text,
/// not registry dumps or informal notes. Contact is in-app support only.
class LegalSection {
  const LegalSection({
    required this.heading,
    required this.paragraphs,
    this.bullets = const [],
  });

  final String heading;
  final List<String> paragraphs;
  final List<String> bullets;
}

class LegalOperatorCard {
  const LegalOperatorCard({
    required this.corridorLabel,
    required this.companyName,
    required this.registrationLabel,
    required this.registeredOffice,
  });

  final String corridorLabel;
  final String companyName;
  final String registrationLabel;
  final String registeredOffice;
}

class LegalDocumentModel {
  const LegalDocumentModel({
    required this.title,
    required this.lastUpdated,
    required this.intro,
    required this.operators,
    required this.sections,
  });

  final String title;
  final String lastUpdated;
  final String intro;
  final List<LegalOperatorCard> operators;
  final List<LegalSection> sections;
}

/// In-app legal documents. Not a substitute for counsel-reviewed contracts.
class LegalDocuments {
  static List<LegalOperatorCard> get _operators => [
        LegalOperatorCard(
          corridorLabel: 'United Kingdom',
          companyName: GudGideLegal.ukCompanyName,
          registrationLabel:
              'Company No. ${GudGideLegal.ukCompanyNumber} (${GudGideLegal.ukJurisdiction})',
          registeredOffice: GudGideLegal.ukAddress,
        ),
        LegalOperatorCard(
          corridorLabel: 'Nigeria',
          companyName: GudGideLegal.ngCompanyName,
          registrationLabel: 'RC ${GudGideLegal.ngRcNumber}',
          registeredOffice: GudGideLegal.ngRegisteredAddress,
        ),
      ];

  static LegalDocumentModel get termsAndConditions => LegalDocumentModel(
        title: 'Terms and Conditions',
        lastUpdated: '12 November 2026',
        intro:
            'These Terms govern your access to and use of gudgide. By creating an account or using the service, you agree to these Terms. If you do not agree, do not use gudgide.',
        operators: _operators,
        sections: [
          LegalSection(
            heading: '1. Contracting parties',
            paragraphs: [
              'Recapture Me Ltd (United Kingdom) and RECAPTURE LTD (Nigeria) are one and the same company. We are registered in both countries to meet legal requirements and to serve customers properly in each market.',
              'The registrations listed above are that single company\'s UK and Nigeria filings. Your corridor (United Kingdom or Nigeria) determines which registration and registered office apply for local compliance and customer support — not separate unrelated businesses.',
              'gudgide is the trading name used by Recapture for this product.',
            ],
          ),
          LegalSection(
            heading: '2. The service',
            paragraphs: [
              'gudgide provides information, settlement guidance, community features, journey tools, and related services for people relocating between Nigeria and the United Kingdom.',
              'AI-generated content is general information only. It is not personalised immigration, legal, financial, or medical advice. Decisions that depend on your personal circumstances should be confirmed with a suitably qualified human adviser or regulated professional.',
            ],
          ),
          LegalSection(
            heading: '3. Eligibility and accounts',
            paragraphs: [
              'You must be legally capable of entering into these Terms in your place of residence. You must provide accurate account information and keep it up to date.',
              'Some features, including community chat, may require identity confirmation. We may suspend, restrict, or terminate accounts that breach these Terms, abuse other users, attempt fraud, or misuse the platform.',
            ],
          ),
          LegalSection(
            heading: '4. Acceptable use',
            paragraphs: [
              'You agree to use gudgide lawfully and respectfully. Without limitation, you must not:',
            ],
            bullets: [
              'Present unverified immigration or legal statements as personalised advice;',
              'Solicit users to move conversations or payments off the platform;',
              'Share another person’s personal data without a lawful basis;',
              'Attempt fraud, phishing, or unauthorised access;',
              'Use tools that conceal your location where corridor accuracy is required for the feature you are using.',
            ],
          ),
          LegalSection(
            heading: '5. Fees and payments',
            paragraphs: [
              'Where a feature is paid, the price is shown before you confirm payment. United Kingdom corridor payments may be processed by Stripe. Nigeria corridor payments may be processed by Paystack.',
              'Job seekers are not charged by gudgide for job placement.',
            ],
          ),
          LegalSection(
            heading: '6. Liability',
            paragraphs: [
              'To the fullest extent permitted by law, gudgide and Recapture (under either registration) are not liable for losses arising from reliance on general information in the app, from third-party services, or from events outside our reasonable control.',
              'Nothing in these Terms excludes or limits liability that cannot be excluded or limited under applicable law, including liability for death or personal injury caused by negligence, or for fraud or fraudulent misrepresentation.',
              'Additional customer-protection commitments are set out in the Customer Protection Policy.',
            ],
          ),
          LegalSection(
            heading: '7. Data protection',
            paragraphs: [
              'We process personal data as needed to provide and secure the service. United Kingdom processing is handled under UK data-protection law. Nigeria processing is handled under applicable Nigerian data-protection requirements. Identity documents are used only where required for verification or compliance.',
            ],
          ),
          LegalSection(
            heading: '8. Changes',
            paragraphs: [
              'We may update these Terms from time to time. Material changes will be notified in the app. Continued use after the effective date of updated Terms constitutes acceptance of the revised Terms.',
            ],
          ),
          LegalSection(
            heading: '9. Support and notices',
            paragraphs: [
              'For questions, complaints, or notices about these Terms, use in-app chat or the support channels available in your account. Staff and administrators respond through the gudgide dashboard. Do not rely on external email for service of support requests.',
            ],
          ),
          LegalSection(
            heading: '10. Governing law',
            paragraphs: [
              'These Terms are governed by the laws of England and Wales for users whose corridor is the United Kingdom, and by the laws of the Federal Republic of Nigeria for users whose corridor is Nigeria — reflecting the same Recapture company\'s registration in each country — in each case without prejudice to mandatory consumer protections that apply where you live.',
            ],
          ),
        ],
      );

  static LegalDocumentModel get customerProtection => LegalDocumentModel(
        title: 'Customer Protection Policy',
        lastUpdated: '12 November 2026',
        intro:
            'This Policy explains how gudgide protects customers and how you can raise concerns. It applies alongside the Terms and Conditions.',
        operators: _operators,
        sections: [
          LegalSection(
            heading: '1. Accountability',
            paragraphs: [
              'Recapture Me Ltd (United Kingdom) and RECAPTURE LTD (Nigeria) are one and the same company, registered in both countries to meet legal requirements and serve customers properly. That company is accountable for gudgide. Your corridor identifies which registration and office apply for your experience and local compliance.',
            ],
          ),
          LegalSection(
            heading: '2. Core protections',
            paragraphs: [
              'We apply the following safeguards when you use gudgide:',
            ],
            bullets: [
              'Clear company identity — UK and Nigeria registration details for the same Recapture company are shown in this Policy and the Terms;',
              'No job-placement fees for job seekers;',
              'AI guidance is general information only; personalised or high-risk cases are escalated to human support or regulated partners where required;',
              'Community moderation for solicitation, fraud patterns, and misuse of personal data;',
              'Transparent pricing before any paid charge; payments processed by Stripe (UK corridor) or Paystack (Nigeria corridor).',
            ],
          ),
          LegalSection(
            heading: '3. Complaints and enquiries',
            paragraphs: [
              'Raise complaints, refund requests, and service enquiries through in-app chat or the support tools in your account. Our staff and administrators respond via the gudgide dashboard.',
              'We aim to acknowledge complaints promptly and to resolve them fairly. If a matter requires escalation, we will tell you within the app.',
            ],
          ),
          LegalSection(
            heading: '4. Vulnerable customers',
            paragraphs: [
              'If you indicate distress or a high-risk immigration situation, automated advice may pause and human support will be engaged. We will not pressure you into paid advice.',
            ],
          ),
          LegalSection(
            heading: '5. Data rights',
            paragraphs: [
              'Subject to legal retention requirements, you may request access to, correction of, or deletion of personal data we hold about you by contacting support in the app.',
            ],
          ),
          LegalSection(
            heading: '6. Regulatory routing',
            paragraphs: [
              'Personalised immigration advice may only be given by appropriately regulated advisers where the law requires it. gudgide routes those cases; it does not replace regulated advice.',
            ],
          ),
        ],
      );
}
