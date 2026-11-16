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
  }
  for (final section in doc.sections) {
    buffer.write(section.heading);
    for (final p in section.paragraphs) {
      buffer.write(p);
    }
    for (final b in section.bullets) {
      buffer.write(b);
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
    expect(terms, contains('one and the same company'));
    expect(terms, contains('registered in both countries'));
    expect(terms, contains(GudGideLegal.tradingName));
    expect(terms, contains('trading name'));
    expect(GudGideLegal.tradingName, 'gudgide');

    expect(protection, contains(GudGideLegal.ukCompanyNumber));
    expect(protection, contains(GudGideLegal.ngRcNumber));
    expect(protection, contains('in-app chat'));
    expect(protection, contains(GudGideLegal.ngRegisteredAddress));
    expect(protection, contains('one and the same company'));
    expect(protection, contains(GudGideLegal.tradingName));
  });

  test('onboarding trust copy exposes dual registry numbers and links', () {
    expect(
      GudGideLegal.onboardingTrustMessage,
      contains('You are protected'),
    );
    expect(
      GudGideLegal.onboardingTrustMessage,
      contains(GudGideLegal.ukCompanyNumber),
    );
    expect(
      GudGideLegal.onboardingTrustMessage,
      contains(GudGideLegal.ngRcNumber),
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
  });

  test('legal docs exclude email and non-essential filings', () {
    final terms = _flatten(LegalDocuments.termsAndConditions);
    final protection = _flatten(LegalDocuments.customerProtection);
    final combined = '$terms\n$protection';

    expect(combined, isNot(contains('@')));
    expect(combined, isNot(contains('gmail.com')));
    expect(combined, isNot(contains('Share capital')));
    expect(combined, isNot(contains('director')));
    expect(combined, isNot(contains('#')));
  });
}
