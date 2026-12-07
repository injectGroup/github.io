import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/workspace/workspace_event_remind.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';

void main() {
  final now = DateTime.utc(2026, 6, 1, 12);
  final due = DateTime.utc(2026, 6, 10, 15);

  group('defaultRemindLead', () {
    test('critical is 2 days', () {
      expect(defaultRemindLead(critical: true), const Duration(days: 2));
    });
    test('non-critical is 12 hours', () {
      expect(defaultRemindLead(critical: false), const Duration(hours: 12));
    });
  });

  group('effectiveRemindAt', () {
    test('uses default lead when remindAt null', () {
      final when = effectiveRemindAt(
        dueAt: due,
        critical: true,
        now: now,
      );
      expect(when, DateTime.utc(2026, 6, 8, 15));
    });

    test('honours remindAt override', () {
      final prefer = DateTime.utc(2026, 6, 9, 9);
      final when = effectiveRemindAt(
        dueAt: due,
        critical: true,
        remindAt: prefer,
        now: now,
      );
      expect(when, prefer);
    });

    test('returns null when override is after due', () {
      expect(
        effectiveRemindAt(
          dueAt: due,
          critical: true,
          remindAt: due.add(const Duration(hours: 1)),
          now: now,
        ),
        isNull,
      );
    });

    test('returns null when remind already passed', () {
      expect(
        effectiveRemindAt(
          dueAt: due,
          critical: true,
          remindAt: now.subtract(const Duration(hours: 1)),
          now: now,
        ),
        isNull,
      );
    });

    test('falls back to due when default lead already passed', () {
      final soonDue = now.add(const Duration(minutes: 10));
      final when = effectiveRemindAt(
        dueAt: soonDue,
        critical: false,
        now: now,
      );
      expect(when, soonDue);
    });

    test('returns null when due itself already passed', () {
      expect(
        effectiveRemindAt(
          dueAt: now.subtract(const Duration(minutes: 1)),
          critical: false,
          now: now,
        ),
        isNull,
      );
    });
  });

  group('isValidRemindAt', () {
    test('accepts future remind before due', () {
      expect(
        isValidRemindAt(
          dueAt: due,
          remindAt: DateTime.utc(2026, 6, 9, 10),
          now: now,
        ),
        isTrue,
      );
    });

    test('rejects at or after due', () {
      expect(
        isValidRemindAt(dueAt: due, remindAt: due, now: now),
        isFalse,
      );
    });
  });

  group('WorkspaceCalendarEvent remindAt', () {
    test('round-trips through Firestore map', () {
      final event = WorkspaceCalendarEvent(
        id: 'manual_abc',
        title: 'TB test',
        dueAt: due,
        source: WorkspaceEventSource.manual,
        critical: true,
        remindAt: DateTime.utc(2026, 6, 8, 9),
      );
      final again = WorkspaceCalendarEvent.fromMap(event.toFirestore());
      expect(again.remindAt?.toUtc(), DateTime.utc(2026, 6, 8, 9));
      expect(again.critical, isTrue);
    });

    test('omits remindAt when null', () {
      final event = WorkspaceCalendarEvent(
        id: 'manual_x',
        title: 'Flight',
        dueAt: due,
        source: WorkspaceEventSource.manual,
      );
      expect(event.toFirestore().containsKey('remindAt'), isFalse);
      expect(WorkspaceCalendarEvent.fromMap(event.toFirestore()).remindAt, isNull);
    });
  });
}
