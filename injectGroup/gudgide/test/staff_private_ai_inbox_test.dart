import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/services/staff_private_ai_inbox_service.dart';

void main() {
  test('parses engaged PAI room and owner from room id', () {
    final row = staffPrivateAiInboxThreadFromMap('pai_member1', {
      'kind': 'private_ai',
      'staffEngaged': true,
      'corridor': 'NG',
      'lastMessageAuthorId': 'member1',
      'lastMessageAt': DateTime.utc(2026, 4, 1),
    });
    expect(row, isNotNull);
    expect(row!.ownerUid, 'member1');
    expect(row.corridor, 'NG');
    expect(row.awaitingStaff, isTrue);
  });

  test('prefers ownerUid field and skips unengaged rooms', () {
    final engaged = staffPrivateAiInboxThreadFromMap('pai_x', {
      'staffEngaged': true,
      'ownerUid': 'explicitOwner',
      'lastMessageAuthorId': 'staff9',
    });
    expect(engaged?.ownerUid, 'explicitOwner');
    expect(engaged?.awaitingStaff, isFalse);

    expect(
      staffPrivateAiInboxThreadFromMap('pai_x', {
        'kind': 'private_ai',
      }),
      isNull,
    );
    expect(
      staffPrivateAiInboxThreadFromMap('uk_general', {
        'staffEngaged': true,
      }),
      isNull,
    );
  });

  test('accepts legacy staffEngagedAt without boolean', () {
    final row = staffPrivateAiInboxThreadFromMap('pai_legacy', {
      'staffEngagedAt': DateTime.utc(2026, 3, 1),
      'lastMessageAuthorId': 'legacy',
    });
    expect(row?.ownerUid, 'legacy');
    expect(row?.awaitingStaff, isTrue);
  });
}
