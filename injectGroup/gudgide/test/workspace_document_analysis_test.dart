import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/workspace/workspace_document_analysis.dart';

void main() {
  test('WorkspaceDocReadFields parses expiry and ignores empty strings', () {
    final fields = WorkspaceDocReadFields.fromMap({
      'ok': true,
      'holderName': ' Ada ',
      'dateOfBirth': '',
      'documentNumber': 'X1',
      'expiresAt': '2028-06-15T00:00:00.000Z',
      'confidence': 'high',
    });
    expect(fields.holderName, 'Ada');
    expect(fields.dateOfBirth, isNull);
    expect(fields.documentNumber, 'X1');
    expect(fields.expiresAt?.year, 2028);
    expect(fields.hasAnySuggestion, isTrue);
  });

  test('WorkspaceDocLeaseReview keeps flags and https citations', () {
    final review = WorkspaceDocLeaseReview.fromMap({
      'ok': true,
      'summary': 'Cash risk',
      'flags': [
        {
          'title': 'Cash only',
          'detail': 'Before viewing',
          'severity': 'high',
        },
      ],
      'citations': [
        {
          'title': 'GOV.UK',
          'url': 'https://www.gov.uk/tenancy-deposit-protection',
        },
      ],
      'disclaimer': 'Assistive only.',
    });
    expect(review.summary, 'Cash risk');
    expect(review.flags.single.severity, 'high');
    expect(review.citations.single.url, startsWith('https://'));
    final prose = review.toCompanionMessage();
    expect(prose, contains('Cash risk'));
    expect(prose, contains('[High] Cash only'));
    expect(prose, contains('Assistive only'));
    expect(prose, isNot(contains('Review lease')));
  });
}
