import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/services/admin_notification_service.dart';

void main() {
  group('adminKnowledgeReviewAlertIds', () {
    test('matches by stored documentId', () {
      final ids = adminKnowledgeReviewAlertIds(
        notices: [
          MapEntry('a1', {
            'deepLink': kAdminKnowledgeReviewsDeepLink,
            'documentId': 'govuk-skilled-worker',
            'body': 'unrelated text',
          }),
          MapEntry('a2', {
            'deepLink': 'admin.safety.flags',
            'documentId': 'govuk-skilled-worker',
          }),
        ],
        documentId: 'govuk-skilled-worker',
      );
      expect(ids, ['a1']);
    });

    test('matches by escalation sourceId', () {
      final ids = adminKnowledgeReviewAlertIds(
        notices: [
          MapEntry('esc_row', {
            'deepLink': kAdminKnowledgeReviewsDeepLink,
            'sourceId': 'esc_abc123',
            'body': 'corpus_change_tier1 · snippet',
          }),
        ],
        documentId: 'govuk-skilled-worker',
        escalationSourceIds: {'esc_abc123'},
      );
      expect(ids, ['esc_row']);
    });

    test('matches by title in body for older alerts', () {
      final ids = adminKnowledgeReviewAlertIds(
        notices: [
          MapEntry('old', {
            'deepLink': kAdminKnowledgeReviewsDeepLink,
            'body': 'Skilled Worker visa · Tier 1 material change',
          }),
          MapEntry('other', {
            'deepLink': kAdminKnowledgeReviewsDeepLink,
            'body': 'Student visa · Tier 1 material change',
          }),
        ],
        documentId: 'govuk-skilled-worker',
        title: 'Skilled Worker visa',
      );
      expect(ids, ['old']);
    });

    test('ignores empty documentId', () {
      final ids = adminKnowledgeReviewAlertIds(
        notices: [
          MapEntry('a1', {
            'deepLink': kAdminKnowledgeReviewsDeepLink,
            'documentId': 'x',
          }),
        ],
        documentId: '  ',
        title: 'Anything',
      );
      expect(ids, isEmpty);
    });
  });
}
