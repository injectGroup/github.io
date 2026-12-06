import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/inline_notice_manager.dart';
import 'package:gudgide/widgets/inline_notice.dart';
import 'package:material_ui/material_ui.dart';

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

  test('inlineNoticeColors keep opaque success/error for readable gates', () {
    // Why: avoid GudGideTheme.light() (Google Fonts) in a pure unit test.
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: Color(0xFF7B5800),
      onPrimary: Color(0xFFFFFFFF),
      primaryContainer: Color(0xFFFFDEA5),
      onPrimaryContainer: Color(0xFF271900),
      secondary: Color(0xFF6C5C3F),
      onSecondary: Color(0xFFFFFFFF),
      error: Color(0xFFBA1A1A),
      onError: Color(0xFFFFFFFF),
      errorContainer: Color(0xFFFFDAD6),
      onErrorContainer: Color(0xFF410002),
      surface: Color(0xFFF7F0E7),
      onSurface: Color(0xFF1E1B16),
    );
    final success = inlineNoticeColors(scheme, InlineNoticeKind.success);
    final error = inlineNoticeColors(scheme, InlineNoticeKind.error);
    expect(success.foreground, scheme.onPrimaryContainer);
    expect(error.foreground, scheme.onErrorContainer);
    expect(success.background.a, greaterThan(0.8));
    expect(error.background.a, greaterThan(0.8));
  });

  test('inlineNoticeSnackBarFromScheme uses error container colours', () {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: Color(0xFF7B5800),
      onPrimary: Color(0xFFFFFFFF),
      secondary: Color(0xFF6C5C3F),
      onSecondary: Color(0xFFFFFFFF),
      error: Color(0xFFBA1A1A),
      onError: Color(0xFFFFFFFF),
      errorContainer: Color(0xFFFFDAD6),
      onErrorContainer: Color(0xFF410002),
      surface: Color(0xFFF7F0E7),
      onSurface: Color(0xFF1E1B16),
    );
    final bar = inlineNoticeSnackBarFromScheme(
      scheme,
      message: 'Finish your identity on Profile to post in chat.',
      kind: InlineNoticeKind.error,
    );
    expect(bar.backgroundColor?.a, greaterThan(0.8));
    final text = bar.content as Text;
    expect(text.data, contains('Finish your identity'));
    expect(text.style?.color, scheme.onErrorContainer);
  });
}
