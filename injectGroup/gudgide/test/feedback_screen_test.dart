import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/services/feedback_service.dart';
import 'package:gudgide/widgets/feedback_screen.dart';

/// Records submit arguments; avoids touching Firebase.
class _FakeFeedbackService implements FeedbackService {
  List<Uint8List>? lastScreenshots;

  String? lastCategory;

  @override
  Future<FeedbackSubmitResult> submit({
    required SessionState session,
    required String menu,
    required String note,
    String kind = 'feedback',
    String category = 'general',
    List<Uint8List> screenshots = const [],
  }) async {
    lastScreenshots = screenshots;
    lastCategory = category;
    return FeedbackSubmitResult(
      ok: true,
      screenshotsSaved: screenshots.length,
    );
  }

  @override
  Stream<List<StaffFeedbackEntry>> watchInbox({int limit = 50}) =>
      const Stream.empty();

  @override
  Future<FeedbackStatusResult> markStatus({
    required String feedbackId,
    required String status,
  }) async =>
      const FeedbackStatusResult(ok: true);
}

void main() {
  testWidgets('feedback screen offers screenshot attach and text-only submit',
      (tester) async {
    final service = _FakeFeedbackService();
    await tester.pumpWidget(
      MaterialApp(
        home: FeedbackScreen(
          session: SessionState(),
          menu: 'Profile',
          feedbackService: service,
        ),
      ),
    );

    expect(find.text('Add screenshot'), findsOneWidget);
    expect(find.text('Complaint'), findsOneWidget);
    expect(find.text('Feature request'), findsOneWidget);

    FilledButton submit() =>
        tester.widget<FilledButton>(find.byType(FilledButton));
    expect(submit().onPressed, isNull, reason: 'nothing to send yet');

    await tester.enterText(find.byType(TextField), 'Button overlaps text');
    await tester.pump();
    expect(submit().onPressed, isNull, reason: 'category still required');

    await tester.tap(find.text('Bug'));
    await tester.pump();
    expect(submit().onPressed, isNotNull);
    await tester.tap(find.text('Submit'));
    await tester.pump();

    expect(service.lastScreenshots, isEmpty);
    expect(service.lastCategory, 'bug');
  });

  test('screenshot limits mirror the callable contract', () {
    expect(FeedbackService.maxScreenshots, 3);
    expect(FeedbackService.maxScreenshotBytes, lessThan(1600 * 1024));
  });
}
