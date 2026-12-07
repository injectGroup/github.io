import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/features/legal/legal_documents.dart';

String _flatten(LegalDocumentModel doc) {
  final buffer = StringBuffer()
    ..write(doc.title)
    ..write(doc.intro);
  for (final op in doc.operators) {
    buffer
      ..write(op.corridorLabel)
      ..write(op.companyName)
      ..write(op.registrationLabel)
      ..write(op.registeredOffice);
    if (op.verifyLabel != null) buffer.write(op.verifyLabel);
  }
  for (final section in doc.sections) {
    buffer.write(section.heading);
    for (final p in section.paragraphs) {
      buffer.write(p);
    }
    for (final b in section.bullets) {
      buffer.write(b);
    }
    for (final p in section.closingParagraphs) {
      buffer.write(p);
    }
  }
  return buffer.toString();
}

void main() {
  test('legal docs name both UK and Nigeria Recapture registrations', () {
    final terms = _flatten(LegalDocuments.termsAndConditions);
    final protection = _flatten(LegalDocuments.customerProtection);

    expect(terms, contains(GudGideLegal.ukCompanyNumber));
    expect(terms, contains(GudGideLegal.ngRcNumber));
    expect(terms, contains('Recapture Me Ltd'));
    expect(terms, contains('RECAPTURE LTD'));
    expect(terms, contains('Yaba'));
    expect(terms, contains('RECAPTURE LTD (Nigeria) is a separate company'));
    expect(terms, contains('holds the Apple App Store developer account'));
    expect(terms, contains('local partners rather than a local company'));
    expect(terms, contains(GudGideLegal.tradingName));
    expect(terms, contains('trading name'));
    expect(GudGideLegal.tradingName, 'gudgide');

    expect(protection, contains(GudGideLegal.ukCompanyNumber));
    expect(protection, contains(GudGideLegal.ngRcNumber));
    expect(protection, contains('in-app chat'));
    expect(protection, contains(GudGideLegal.ngRegisteredAddress));
    expect(protection, contains('RECAPTURE LTD (Nigeria) is a separate company'));
    expect(protection, contains('local partners and no local company'));
    expect(protection, contains(GudGideLegal.tradingName));
  });

  test('product trust copy omits filings; registry links stay for legal docs',
      () {
    expect(GudGideLegal.onboardingTrustMessage, contains('You are protected'));
    expect(GudGideLegal.onboardingTrustMessage, contains('Customer Protection'));
    expect(
      GudGideLegal.onboardingTrustMessage,
      isNot(contains(GudGideLegal.ukCompanyNumber)),
    );
    expect(
      GudGideLegal.onboardingTrustMessage,
      isNot(contains(GudGideLegal.ngRcNumber)),
    );
    expect(
      GudGideLegal.onboardingTrustMessage,
      isNot(contains(GudGideLegal.ukCompanyName)),
    );
    expect(
      GudGideLegal.onboardingTrustMessage,
      isNot(contains(GudGideLegal.ngCompanyName)),
    );
    expect(GudGideLegal.profileTrustMessage, contains('You are protected'));
    expect(
      GudGideLegal.profileTrustMessage,
      isNot(contains(GudGideLegal.ukCompanyNumber)),
    );
    expect(
      GudGideLegal.ukCompaniesHouseUrl,
      contains(GudGideLegal.ukCompanyNumber),
    );
    expect(GudGideLegal.ngCacPortalUrl, contains('cac.gov.ng'));
    expect(GudGideLegal.registryVerifyLinks, hasLength(2));
    expect(
      GudGideLegal.registryVerifyLinks.map((l) => l.label).toList(),
      containsAll(['Companies House (UK)', 'CAC (Nigeria)']),
    );
    final operators = LegalDocuments.termsAndConditions.operators;
    expect(operators.map((o) => o.verifyLabel).toList(),
        containsAll(['Companies House (UK)', 'CAC (Nigeria)']));
  });

  test('community rules list R1 to R11 and the chat-only ban', () {
    final rules = _flatten(LegalDocuments.communityRules);

    for (var n = 1; n <= 11; n++) {
      expect(rules, contains('R$n ·'), reason: 'rule R$n missing');
    }
    expect(rules, contains('Strikes do not expire'));
    expect(rules, contains('Your account stays open'));
    expect(rules, isNot(contains('@')));
    expect(rules, isNot(contains('#')));
  });

  test('terms disclose security signals, ban record and appeals', () {
    final terms = _flatten(LegalDocuments.termsAndConditions);
    final protection = _flatten(LegalDocuments.customerProtection);

    expect(terms, contains('IP address'));
    expect(terms, contains('identifier created for your installation'));
    expect(terms, contains('even if you delete your account'));
    expect(terms, contains('review any strike, restriction, or ban'));
    expect(protection, contains('limited record of the ban'));
  });

  test('terms make subscription the basis of general use', () {
    final terms = _flatten(LegalDocuments.termsAndConditions);

    expect(
      terms,
      contains('general use of gudgide is on a subscription basis'),
    );
    expect(terms, contains('Subscriptions, fees and payments'));
    expect(terms, contains('renews every month until you cancel it'));
    expect(terms, contains('You can cancel at any time'));
    expect(
      terms,
      contains(
        'paying for continued use of the app under the Plus plan and for '
        'access to the Plus features listed below',
      ),
    );
    expect(terms, contains('Journey Stages 2 to 7'));
    expect(terms, contains('Document checks'));
    expect(terms, contains('Smart Notes'));
  });

  test('customer protection covers UK and Nigeria rights and reporting', () {
    final protection = _flatten(LegalDocuments.customerProtection);

    expect(protection, contains('Consumer Rights Act 2015'));
    expect(protection, contains('Consumer Contracts Regulations 2013'));
    expect(protection, contains('Information Commissioner'));
    expect(
      protection,
      contains('Federal Competition and Consumer Protection Act 2018'),
    );
    expect(protection, contains('Nigeria Data Protection Act 2023'));
    expect(protection, contains('fccpc.gov.ng'));
    expect(protection, contains('ndpc.gov.ng'));
    expect(protection, contains('Reporting a problem or reporting us'));
    expect(protection, contains('cancel at any time'));
  });

  test('refund text follows store policy and never names a web checkout', () {
    final terms = _flatten(LegalDocuments.termsAndConditions);
    final protection = _flatten(LegalDocuments.customerProtection);

    // Why: Apple guideline 3.1.1(a) bars promoting other purchase routes in
    // the app for UK and Nigeria storefronts, so no legal text may name one.
    final privacy = _flatten(LegalDocuments.privacyPolicy);
    for (final text in [terms, protection, privacy]) {
      expect(text.toLowerCase(), isNot(contains('web checkout')));
      expect(text.toLowerCase(), isNot(contains('web purchase')));
      expect(text.toLowerCase(), isNot(contains('web customers')));
    }
    expect(terms, contains('are refunded under Apple\'s own policy'));
    // Why: guideline 2.3.10 bars naming other mobile platforms in the app.
    for (final text in [terms, protection, privacy]) {
      expect(text, isNot(contains('Google Play')));
    }
    expect(terms, contains('Nothing in this section limits your statutory rights'));
    expect(
      protection,
      contains('Where we are the seller, we cannot make the subscription non-refundable'),
    );
    expect(protection, contains('billing errors and faulty services are refunded'));
  });

  test('privacy policy matches the platform design', () {
    final privacy = _flatten(LegalDocuments.privacyPolicy);

    expect(privacy, contains(GudGideLegal.ukCompanyNumber));
    expect(privacy, contains(GudGideLegal.ngRcNumber));
    expect(privacy, contains('Google Vertex AI'));
    expect(privacy, contains('never sent to the guide'));
    expect(privacy, contains('asks for your permission in the chat'));
    expect(privacy, contains('AI guide'));
    expect(privacy, contains('about 30 days'));
    expect(privacy, contains('30-day cooling-off'));
    expect(privacy, contains('Former Member'));
    expect(privacy, contains('We do not sell it'));
    expect(privacy, contains('up to 90 days'));
    expect(privacy, contains('six years'));
    expect(privacy, isNot(contains('@')));
    expect(privacy, isNot(contains('#')));
  });

  test('legal docs exclude email and non-essential filings', () {
    final terms = _flatten(LegalDocuments.termsAndConditions);
    final protection = _flatten(LegalDocuments.customerProtection);
    final privacy = _flatten(LegalDocuments.privacyPolicy);
    final combined = '$terms\n$protection\n$privacy';

    expect(terms, contains(GudGideLegal.contactEmail));
    expect('$protection$privacy', isNot(contains('@')));
    expect(combined, isNot(contains('gmail.com')));
    expect(combined, isNot(contains('Share capital')));
    expect(combined, isNot(contains('director')));
    expect(combined, isNot(contains('#')));
  });
}
