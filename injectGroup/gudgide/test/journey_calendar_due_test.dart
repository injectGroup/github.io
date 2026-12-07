import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/workspace/journey_calendar_due.dart';

void main() {
  test('confirmedJourneyCalendarDue is null without completedAt', () {
    expect(confirmedJourneyCalendarDue(), isNull);
    expect(confirmedJourneyCalendarDue(completedAt: null), isNull);
  });

  test('confirmedJourneyCalendarDue uses completedAt in UTC', () {
    final local = DateTime(2026, 12, 24, 12);
    final due = confirmedJourneyCalendarDue(completedAt: local);
    expect(due, isNotNull);
    expect(due!.isUtc, isTrue);
    expect(due.toUtc(), local.toUtc());
  });

  test('keepJourneyCalendarEventOnMirror drops invented pending rows', () {
    expect(
      keepJourneyCalendarEventOnMirror(confirmedDue: null, remindAt: null),
      isFalse,
    );
  });

  test('keepJourneyCalendarEventOnMirror keeps confirmed or reminded rows', () {
    expect(
      keepJourneyCalendarEventOnMirror(
        confirmedDue: DateTime.utc(2026, 12, 24),
      ),
      isTrue,
    );
    expect(
      keepJourneyCalendarEventOnMirror(
        confirmedDue: null,
        remindAt: DateTime.utc(2026, 12, 23, 9),
      ),
      isTrue,
    );
  });
}
