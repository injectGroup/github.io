import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/workspace/workspace_document_expiry.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';

void main() {
  final now = DateTime(2026, 6, 15, 10);

  group('WorkspaceDocumentExpiry', () {
    test('daysUntilExpiry is calendar-day based', () {
      expect(
        WorkspaceDocumentExpiry.daysUntilExpiry(
          DateTime(2026, 6, 20),
          now: now,
        ),
        5,
      );
      expect(
        WorkspaceDocumentExpiry.daysUntilExpiry(
          DateTime(2026, 6, 15),
          now: now,
        ),
        0,
      );
      expect(
        WorkspaceDocumentExpiry.daysUntilExpiry(
          DateTime(2026, 6, 10),
          now: now,
        ),
        -5,
      );
    });

    test('daily reminder window is 30 days including past expiry', () {
      expect(
        WorkspaceDocumentExpiry.needsDailyReminder(
          DateTime(2026, 7, 14),
          now: now,
        ),
        isTrue,
      );
      expect(
        WorkspaceDocumentExpiry.needsDailyReminder(
          DateTime(2026, 7, 16),
          now: now,
        ),
        isFalse,
      );
      expect(
        WorkspaceDocumentExpiry.needsDailyReminder(
          DateTime(2026, 6, 1),
          now: now,
        ),
        isTrue,
      );
    });

    test('early nudge schedules while fire time is still ahead', () {
      // 120 days out → nudge in 30 days.
      expect(
        WorkspaceDocumentExpiry.needsEarlyNudge(
          DateTime(2026, 10, 13),
          now: now,
        ),
        isTrue,
      );
      // Inside daily window → nudge not used.
      expect(
        WorkspaceDocumentExpiry.needsEarlyNudge(
          DateTime(2026, 7, 1),
          now: now,
        ),
        isFalse,
      );
      // Past the 90-day mark but before daily → nudge already fired.
      expect(
        WorkspaceDocumentExpiry.needsEarlyNudge(
          DateTime(2026, 8, 1),
          now: now,
        ),
        isFalse,
      );
    });

    test('chip labels cover expired / today / tomorrow / N days', () {
      expect(
        WorkspaceDocumentExpiry.chipLabel(DateTime(2026, 6, 10), now: now),
        'Expired 5 days ago',
      );
      expect(
        WorkspaceDocumentExpiry.chipLabel(DateTime(2026, 6, 15), now: now),
        'Expires today',
      );
      expect(
        WorkspaceDocumentExpiry.chipLabel(DateTime(2026, 6, 16), now: now),
        'Expires tomorrow',
      );
      expect(
        WorkspaceDocumentExpiry.chipLabel(DateTime(2026, 6, 25), now: now),
        'Expires in 10 days',
      );
    });

    test('calendar mirror uses stable id and manual source', () {
      final event = WorkspaceDocumentExpiry.calendarEventFor(
        docId: 'abc',
        title: 'Passport',
        expiresAt: DateTime(2026, 9, 1),
      );
      expect(event.id, 'doc_expiry_abc');
      expect(event.title, 'Passport expires');
      expect(event.source, WorkspaceEventSource.manual);
      expect(event.critical, isTrue);
      expect(event.ruleKey, 'document_expiry');
      expect(WorkspaceDocumentExpiry.isExpiryCalendarEventId(event.id), isTrue);
      expect(
        WorkspaceDocumentExpiry.isExpiryCalendarEventId('manual_x'),
        isFalse,
      );
    });
  });
}
