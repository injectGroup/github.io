import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/features/legal/legal_documents.dart';

void main() {
  test('legal docs name both UK and Nigeria Recapture entities', () {
    final terms = LegalDocuments.termsAndConditions;
    final protection = LegalDocuments.customerProtection;

    expect(terms, contains(GudGuideLegal.ukCompanyNumber));
    expect(terms, contains(GudGuideLegal.ngRcNumber));
    expect(terms, contains('Recapture Me Ltd'));
    expect(terms, contains('RECAPTURE LTD'));
    expect(terms, contains('Yaba'));

    expect(protection, contains(GudGuideLegal.ukCompanyNumber));
    expect(protection, contains(GudGuideLegal.ngRcNumber));
    expect(protection, contains('legally accountable'));
    expect(protection, contains(GudGuideLegal.ngRegisteredAddress));
  });
}
