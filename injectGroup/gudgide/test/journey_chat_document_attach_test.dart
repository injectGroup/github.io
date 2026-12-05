import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/journey/journey_chat_document_attach.dart';
import 'package:gudgide/features/workspace/workspace_document_catalog.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';

void main() {
  group('resolveCatalogItemForJourneyTask', () {
    test('maps housing lease ACT to Documents checklist', () {
      final item = resolveCatalogItemForJourneyTask('s3-housing-lease');
      expect(item, isNotNull);
      expect(item!.id, 'housing_lease');
      expect(item.title, 'Housing lease / tenancy');
    });

    test('maps CV step to Documents checklist', () {
      final item = resolveCatalogItemForJourneyTask('s5-cv');
      expect(item, isNotNull);
      expect(item!.id, 'cv');
    });

    test('returns null for unmapped Journey task', () {
      expect(resolveCatalogItemForJourneyTask('s3-fx-transfer'), isNull);
      expect(resolveCatalogItemForJourneyTask('unknown-task'), isNull);
    });

    test('matches checklistIdForJourneyTask map', () {
      for (final taskId in const [
        's2-workers-english',
        's3-housing-lease',
        's5-cv',
      ]) {
        final checklistId = checklistIdForJourneyTask(taskId);
        final item = resolveCatalogItemForJourneyTask(taskId);
        expect(checklistId, isNotNull);
        expect(item?.id, checklistId);
      }
    });
  });

  group('journeyDocumentAttachedMessage', () {
    test('on written-terms ACT includes isWrittenTerms coaching', () {
      final msg = journeyDocumentAttachedMessage(
        checklistItemId: 'housing_lease',
        title: 'Housing lease / tenancy',
        journeyTaskId: 's3-housing-lease',
      );
      expect(msg, contains('[JOURNEY_DOCUMENT_ATTACHED]'));
      expect(msg, contains('checklistItemId=housing_lease'));
      expect(msg, contains('journeyTaskId=s3-housing-lease'));
      expect(msg, contains('Housing lease / tenancy'));
      expect(msg, contains('list_workspace_summary'));
      expect(msg, contains('mode=understand'));
      expect(msg, contains('isWrittenTerms'));
      expect(msg, contains('filing slot'));
      expect(msg.toLowerCase(), contains('do not tell them to leave chat'));
    });

    test('on Move-in day pack forbids lease red-flag re-coach', () {
      final msg = journeyDocumentAttachedMessage(
        checklistItemId: 'housing_lease',
        title: 'Housing lease / tenancy',
        journeyTaskId: 's4-housing',
      );
      expect(msg, contains('journeyTaskId=s4-housing'));
      expect(msg, contains('Move-in day pack'));
      expect(msg, contains('do NOT reopen lease red-flag'));
      expect(msg, isNot(contains('still ask for the real draft')));
      expect(msg.toLowerCase(), contains('do not tell them to leave chat'));
    });
  });

  group('JourneyChatAttachResult', () {
    test('confirmation names Documents slot', () {
      final item = WorkspaceDocumentCatalog.byId('housing_lease')!;
      final result = JourneyChatAttachResult(
        document: WorkspaceDocument(
          id: 'doc-test',
          checklistItemId: item.id,
          title: item.title,
          sectionTags: item.sectionTags.map((e) => e.tag).toList(),
        ),
        item: item,
      );
      expect(
        result.confirmationLabel,
        'Attached to Documents → Housing lease / tenancy',
      );
    });
  });
}
