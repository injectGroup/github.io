import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/workspace/workspace_document_purpose.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';

void main() {
  group('WorkspaceDocMemberPurpose', () {
    test('round-trips stable ids', () {
      for (final p in WorkspaceDocMemberPurpose.values) {
        expect(parseWorkspaceDocMemberPurpose(p.id), p);
      }
      expect(parseWorkspaceDocMemberPurpose(null), isNull);
      expect(parseWorkspaceDocMemberPurpose('nope'), isNull);
    });
  });

  group('WorkspaceDocument purpose fields', () {
    test('toFirestore / fromFirestore keep purpose metadata', () {
      final doc = WorkspaceDocument(
        id: 'd1',
        checklistItemId: 'custom_1',
        title: 'Meter reading',
        sectionTags: const ['travel'],
        contentType: 'video/mp4',
        memberPurpose: 'housing_inventory',
        memberPurposeNote: 'Gas meter at move-in',
      );
      expect(doc.isVideo, isTrue);
      final map = doc.toFirestore();
      expect(map['memberPurpose'], 'housing_inventory');
      expect(map['memberPurposeNote'], 'Gas meter at move-in');
      final back = WorkspaceDocument.fromFirestore('d1', map);
      expect(back.memberPurpose, 'housing_inventory');
      expect(back.memberPurposeNote, 'Gas meter at move-in');
      expect(back.isVideo, isTrue);
    });
  });
}
