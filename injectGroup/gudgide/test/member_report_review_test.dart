import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/services/member_report_review_service.dart';

void main() {
  test('reads an AI hide decision that was applied to the message', () {
    final item = MemberReportCase.fromData('case1', {
      'ruleLabel': 'Spam or unauthorised promotion',
      'roomId': 'uk_launchpad',
      'messageText': 'Buy visas here',
      'note': 'advert',
      'aiReview': {
        'status': 'ok',
        'decision': 'hide',
        'reason': 'Offers to sell visas.',
        'applied': true,
      },
    });

    expect(item.ruleLabel, 'Spam or unauthorised promotion');
    expect(item.messageText, 'Buy visas here');
    expect(item.reporterNote, 'advert');
    expect(item.aiStatus, 'ok');
    expect(item.aiDecision, 'hide');
    expect(item.aiApplied, isTrue);
  });

  test('a failed AI review is shown as failed and not applied', () {
    final item = MemberReportCase.fromData('case2', {
      'ruleId': 'R5',
      'aiReview': {'status': 'failed', 'error': 'timeout'},
    });

    expect(item.ruleLabel, 'R5');
    expect(item.aiStatus, 'failed');
    expect(item.aiDecision, isNull);
    expect(item.aiApplied, isFalse);
  });

  test('a case without an AI review yet has no AI status', () {
    final item = MemberReportCase.fromData('case3', {
      'ruleLabel': 'Harassment or disrespect',
      'roomId': 'ng_arrival',
    });

    expect(item.aiStatus, isNull);
    expect(item.messageText, '(message no longer available)');
    expect(item.reporterNote, isEmpty);
  });

  test('staff actions map to the callable wire values', () {
    expect(MemberReportAction.show.wire, 'show');
    expect(MemberReportAction.hide.wire, 'hide');
  });
}
