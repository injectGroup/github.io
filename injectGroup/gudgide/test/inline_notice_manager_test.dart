import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/inline_notice_manager.dart';

void main() {
  late InlineNoticeManager manager;

  setUp(() {
    manager = InlineNoticeManager.instance;
    manager.clearAll();
  });

  tearDown(() {
    manager.clearAll();
  });

  test('success notice is stored per slot', () {
    manager.success('phone-uk', 'phone number confirmed');
    final notice = manager.noticeFor('phone-uk');
    expect(notice, isNotNull);
    expect(notice!.kind, InlineNoticeKind.success);
    expect(notice.message, 'phone number confirmed');
  });

  test('clear removes notice', () {
    manager.error('ng-nin', 'Couldn’t confirm NIN');
    manager.clear('ng-nin');
    expect(manager.noticeFor('ng-nin'), isNull);
  });

  test('loading does not auto-dismiss immediately', () {
    manager.loading('phone-ng', 'Checking…');
    expect(manager.noticeFor('phone-ng')?.kind, InlineNoticeKind.loading);
  });

  test('auto-dismiss clears success after delay', () async {
    manager.success(
      'uk-id-number',
      'ID number confirmed',
      autoDismiss: const Duration(milliseconds: 50),
    );
    expect(manager.noticeFor('uk-id-number'), isNotNull);
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(manager.noticeFor('uk-id-number'), isNull);
  });
}
