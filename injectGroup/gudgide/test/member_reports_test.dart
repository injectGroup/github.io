import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/member_report_rules.dart';
import 'package:gudgide/features/legal/legal_documents.dart';
import 'package:gudgide/services/community_chat_service.dart';
import 'package:gudgide/services/member_report_service.dart';

RoomMessage _msg(String id, String authorId) => RoomMessage(
  id: id,
  authorId: authorId,
  text: 'text $id',
  createdAt: DateTime.utc(2026, 11, 19),
  status: 'active',
  clientId: id,
);

void main() {
  group('MemberReportRule', () {
    test('only R7 is severe', () {
      final severe = MemberReportRule.values.where((r) => r.severe).toList();
      expect(severe.map((r) => r.ruleId), ['R7']);
    });

    test('members never see staff-only rules R9 or R11', () {
      final ids = MemberReportRule.values.map((r) => r.ruleId).toSet();
      expect(ids, isNot(contains('R9')));
      expect(ids, isNot(contains('R11')));
    });

    test('every rule has a plain-English label', () {
      for (final rule in MemberReportRule.values) {
        expect(rule.label.trim(), isNotEmpty, reason: rule.ruleId);
      }
    });
  });

  group('MemberReportService.visibleMessages', () {
    test('hides reported messages and messages from blocked members', () {
      final messages = [
        _msg('m1', 'alice'),
        _msg('m2', 'bob'),
        _msg('m3', 'carol'),
        _msg('m4', 'alice'),
      ];

      final visible = MemberReportService.visibleMessages(
        messages,
        blockedAuthorIds: {'alice'},
        hiddenMessageIds: {'m3'},
      );

      expect(visible.map((m) => m.id), ['m2']);
    });

    test(
      'keeps the original order and returns everything when nothing is hidden',
      () {
        final messages = [_msg('a', 'x'), _msg('b', 'y'), _msg('c', 'z')];

        final visible = MemberReportService.visibleMessages(
          messages,
          blockedAuthorIds: const {},
          hiddenMessageIds: const {},
        );

        expect(visible.map((m) => m.id), ['a', 'b', 'c']);
      },
    );

    test('a block never hides the AI guide, because its author id differs', () {
      final messages = [_msg('ai1', 'gudgide_ai'), _msg('m1', 'mallory')];

      final visible = MemberReportService.visibleMessages(
        messages,
        blockedAuthorIds: {'mallory'},
        hiddenMessageIds: const {},
      );

      expect(visible.map((m) => m.id), ['ai1']);
    });
  });

  test('Community Rules explain reporting and blocking', () {
    final sections = LegalDocuments.communityRules.sections
        .map((s) => s.heading)
        .toList();
    expect(sections, contains('6. Reporting and blocking'));
    final body = LegalDocuments.communityRules.sections
        .firstWhere((s) => s.heading == '6. Reporting and blocking')
        .paragraphs
        .join(' ');
    expect(body, contains('Report'));
    expect(body, contains('block'));
  });
}
