import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/workspace/workspace_calendar_chrome.dart';

void main() {
  test('day view steps one civil day', () {
    final day = DateTime(2026, 12, 31);
    expect(
      shiftCalendarFocus(
        day: day,
        view: WorkspaceCalendarView.day,
        direction: 1,
      ),
      DateTime(2027, 1, 1),
    );
    expect(
      shiftCalendarFocus(
        day: day,
        view: WorkspaceCalendarView.day,
        direction: -1,
      ),
      DateTime(2026, 12, 30),
    );
  });

  test('week view steps seven days', () {
    final day = DateTime(2026, 3, 1);
    expect(
      shiftCalendarFocus(
        day: day,
        view: WorkspaceCalendarView.week,
        direction: -1,
      ),
      DateTime(2026, 2, 22),
    );
  });

  test('month view clamps when the target month is shorter', () {
    final day = DateTime(2026, 1, 31);
    expect(
      shiftCalendarFocus(
        day: day,
        view: WorkspaceCalendarView.month,
        direction: 1,
      ),
      DateTime(2026, 2, 28),
    );
    expect(
      shiftCalendarFocus(
        day: DateTime(2024, 1, 31),
        view: WorkspaceCalendarView.month,
        direction: 1,
      ),
      DateTime(2024, 2, 29),
    );
  });

  test('month view keeps the day when it exists', () {
    expect(
      shiftCalendarFocus(
        day: DateTime(2026, 12, 7),
        view: WorkspaceCalendarView.month,
        direction: -1,
      ),
      DateTime(2026, 11, 7),
    );
  });
}
