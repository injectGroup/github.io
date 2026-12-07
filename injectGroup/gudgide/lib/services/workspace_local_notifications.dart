import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:gudgide/core/notification_sounds.dart';
import 'package:gudgide/features/notifications/notification_open.dart';
import 'package:gudgide/features/notifications/reminder_alarm_watch.dart';
import 'package:gudgide/features/workspace/workspace_document_expiry.dart';
import 'package:gudgide/features/workspace/workspace_event_remind.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';
import 'package:gudgide/services/device_os_notifications.dart';
import 'package:gudgide/services/native_reminder_alarm.dart';
import 'package:gudgide/services/notification_sound_service.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Schedules free OS-local reminders on iOS/Android; no-ops on web.
///
/// Why: avoid FCM cost for routine Workspace deadlines. Native calendar
/// write is deferred (permissions + weak web story).
class WorkspaceLocalNotifications {
  // Why: same plugin instance DeviceOsNotifications initialized (tap handler).
  FlutterLocalNotificationsPlugin get _plugin =>
      DeviceOsNotifications.sharedPlugin;
  static bool _ready = false;
  late final NotificationSoundService _sounds =
      NotificationSoundService(plugin: DeviceOsNotifications.sharedPlugin);

  /// Calendar deadline one-shots (existing).
  static const int _deadlineIdStart = 1;
  static const int _deadlineIdEnd = 40;

  /// Sound-only companions when AlarmKit / AlarmClock already owns chrome.
  /// Why: separate band so AppDelegate can suppress banner/list and keep
  /// Island design while still playing the Settings alarm tone.
  static const int _deadlineSoundCompanionIdStart = 41;
  static const int _deadlineSoundCompanionIdEnd = 80;

  /// Document expiry daily repeats + 90-day nudges.
  static const int _expiryDailyIdStart = 100;
  static const int _expiryDailyIdEnd = 139;
  static const int _expiryNudgeIdStart = 140;
  static const int _expiryNudgeIdEnd = 179;

  Future<void> ensureInitialized({
    GudgideNotificationSound systemTone =
        GudgideNotificationSound.systemDefault,
    bool vibrationEnabled = true,
  }) async {
    if (kIsWeb || _ready) return;
    try {
      tz_data.initializeTimeZones();
      // Why: DeviceOsNotifications owns plugin.initialize (tap → exact deep
      // link). Re-initialising here would wipe that response handler.
      await DeviceOsNotifications.instance.ensureInitialized(
        systemTone: systemTone,
        vibrationEnabled: vibrationEnabled,
      );
      await _sounds.ensureChannels(
        messageTone: GudgideNotificationSound.messageDefault,
        systemTone: systemTone,
        vibrationEnabled: vibrationEnabled,
      );
      _ready = true;
    } catch (e) {
      debugPrint('workspace_local_notifications_init: $e');
    }
  }

  Future<void> syncMonthEvents(
    List<WorkspaceCalendarEvent> events, {
    required bool notificationsEnabled,
    String? systemSoundId,
    String? alarmSoundId,
    bool vibrationEnabled = true,
  }) async {
    if (kIsWeb || !notificationsEnabled) {
      // Why: always (re)arm/clear the in-app watch — even when OS locals are off
      // or web no-ops — so disabling notifications stops ringing immediately.
      ReminderAlarmWatch.instance.reschedule(
        events,
        notificationsEnabled: false,
      );
      return;
    }
    final tone = GudgideNotificationSound.fromId(
      systemSoundId,
      fallback: GudgideNotificationSound.systemDefault,
    );
    final alarmTone = GudgideNotificationSound.fromId(
      alarmSoundId,
      fallback: GudgideNotificationSound.alarmDefault,
    );
    await ensureInitialized(
      systemTone: tone,
      vibrationEnabled: vibrationEnabled,
    );
    if (!_ready) {
      ReminderAlarmWatch.instance.reschedule(
        events,
        notificationsEnabled: true,
      );
      return;
    }
    try {
      // Why: cancel OS first, then arm in-app catch-up. Reschedule→checkOverdue
      // used to present full-screen rings for leftover/overdue slots before
      // cancelRange ran — and upgrade cold-starts already drained orphan
      // AlarmKit `_slot_` stashes into ReminderAlarmLaunch.
      for (var id = _deadlineIdStart; id <= _deadlineSoundCompanionIdEnd; id++) {
        await _plugin.cancel(id: id);
      }
      // Why: Android AlarmClock / iOS AlarmKit slots are separate from plugin ids.
      await NativeReminderAlarm.instance.cancelRange(
        fromId: _deadlineIdStart,
        toId: _deadlineIdEnd,
      );
      ReminderAlarmWatch.instance.reschedule(
        events,
        notificationsEnabled: true,
      );
      // Why: AlarmKit consent is separate from UNUserNotification — prompt on
      // every sync so already-granted notification users still see Alarms.
      final nativeReady =
          await NativeReminderAlarm.instance.ensureAuthorized();
      debugPrint(
        'workspace_reminder_native_auth: $nativeReady '
        'state=${await NativeReminderAlarm.instance.authorizationState()}',
      );
      // Why: recreate channel when the member changes system/alarm tone in Settings.
      await _sounds.ensureChannels(
        messageTone: GudgideNotificationSound.messageDefault,
        systemTone: tone,
        alarmTone: alarmTone,
        vibrationEnabled: vibrationEnabled,
      );
      final pending = events
          .where((e) =>
              e.status == WorkspaceEventStatus.pending &&
              e.dueAt.isAfter(DateTime.now().toUtc()) &&
              // Why: expiry docs get a dedicated daily scheduler; skip one-shot.
              !WorkspaceDocumentExpiry.isExpiryCalendarEventId(e.id))
          .take(40);
      final scheduleMode = await _alarmScheduleMode();
      var i = 0;
      for (final event in pending) {
        i += 1;
        // Why: honour per-event remindAt when set; else ~2d critical /
        // due-at-event for manual tasks.
        final remindUtc = effectiveRemindAt(
          dueAt: event.dueAt,
          critical: event.critical,
          remindAt: event.remindAt,
        );
        if (remindUtc == null) continue;
        // Why: use UTC location so absolute fire time does not depend on
        // tz.local being configured to the device zone (often still UTC).
        final when = tz.TZDateTime.from(remindUtc, tz.UTC);
        final dueLocal = event.dueAt.toLocal();
        final title =
            event.critical ? 'gudgide reminder' : 'gudgide deadline';
        final openTarget = NotificationOpenTarget(
          deepLink: 'workspace.calendar',
          calendarDay: DateTime(
            dueLocal.year,
            dueLocal.month,
            dueLocal.day,
          ),
          alarm: true,
          title: title,
          body: event.title,
        );
        final payload = encodeOsNotificationPayload(openTarget);
        // Why: native AlarmKit / AlarmClock first. Local plugin banner is only
        // a fallback — otherwise exited-app looks like "just a notification"
        // even when native never scheduled.
        final nativeOk = nativeReady &&
            await NativeReminderAlarm.instance.schedule(
              id: i,
              fireAtUtc: remindUtc,
              title: title,
              body: event.title,
              payload: payload,
            );
        debugPrint(
          'workspace_reminder_slot=$i native=$nativeOk at=$remindUtc',
        );
        if (nativeOk) {
          // Why: sound-only companion — AlarmKit keeps Island design + Open.
          // Same alarm:true payload so a rare NC tap still opens fullscreen,
          // never soft calendar. Do not use detailsForAlarm (banner chrome).
          await _plugin.zonedSchedule(
            id: _deadlineSoundCompanionIdStart + (i - 1),
            title: title,
            body: event.title,
            scheduledDate: when,
            notificationDetails: _sounds.detailsForAlarmSoundOnly(
              alarmTone,
              vibrationEnabled: vibrationEnabled,
            ),
            androidScheduleMode: scheduleMode,
            payload: payload,
          );
        } else {
          // Why: native failed — full local alarm is the only chrome.
          await _plugin.zonedSchedule(
            id: i,
            title: title,
            body: event.title,
            scheduledDate: when,
            notificationDetails: _sounds.detailsForAlarm(
              alarmTone,
              vibrationEnabled: vibrationEnabled,
            ),
            androidScheduleMode: scheduleMode,
            payload: payload,
          );
        }
      }
    } catch (e) {
      debugPrint('workspace_local_notifications_sync: $e');
    }
  }

  /// Daily local reminders near vault expiry + one early 90-day nudge.
  Future<void> syncDocumentExpiry(
    List<WorkspaceDocument> documents, {
    required bool notificationsEnabled,
    String? systemSoundId,
    bool vibrationEnabled = true,
  }) async {
    if (kIsWeb) return;
    final tone = GudgideNotificationSound.fromId(
      systemSoundId,
      fallback: GudgideNotificationSound.systemDefault,
    );
    await ensureInitialized(
      systemTone: tone,
      vibrationEnabled: vibrationEnabled,
    );
    if (!_ready) return;
    try {
      for (var id = _expiryDailyIdStart; id <= _expiryNudgeIdEnd; id++) {
        await _plugin.cancel(id: id);
      }
      if (!notificationsEnabled) return;

      await _sounds.ensureChannels(
        messageTone: GudgideNotificationSound.messageDefault,
        systemTone: tone,
        vibrationEnabled: vibrationEnabled,
      );

      final withExpiry = documents
          .where((d) => d.expiresAt != null)
          .toList(growable: false)
        ..sort((a, b) => a.expiresAt!.compareTo(b.expiresAt!));

      var dailySlot = 0;
      var nudgeSlot = 0;
      final now = DateTime.now();

      for (final doc in withExpiry) {
        final expiresAt = doc.expiresAt!;
        final title = doc.title.trim().isEmpty ? 'Document' : doc.title.trim();
        final openDocs = encodeOsNotificationPayload(
          NotificationOpenTarget(
            deepLink: 'workspace.documents',
            documentId: doc.id,
          ),
        );

        if (WorkspaceDocumentExpiry.needsDailyReminder(expiresAt, now: now) &&
            dailySlot < (_expiryDailyIdEnd - _expiryDailyIdStart + 1)) {
          final first = WorkspaceDocumentExpiry.nextReminderLocal(from: now);
          final when = tz.TZDateTime.from(first, tz.local);
          final days = WorkspaceDocumentExpiry.daysUntilExpiry(
            expiresAt,
            now: now,
          );
          final body = days < 0
              ? '$title expired. Renew or replace it in Documents.'
              : days == 0
                  ? '$title expires today. Open Documents to renew.'
                  : '$title expires in $days days. Keep it current in Documents.';
          await _plugin.zonedSchedule(
            id: _expiryDailyIdStart + dailySlot,
            title: 'Document expiring',
            body: body,
            scheduledDate: when,
            notificationDetails: _sounds.detailsForSystem(
              tone,
              vibrationEnabled: vibrationEnabled,
            ),
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            matchDateTimeComponents: DateTimeComponents.time,
            payload: openDocs,
          );
          dailySlot += 1;
        }

        if (WorkspaceDocumentExpiry.needsEarlyNudge(expiresAt, now: now) &&
            nudgeSlot < (_expiryNudgeIdEnd - _expiryNudgeIdStart + 1)) {
          final nudgeAt = WorkspaceDocumentExpiry.earlyNudgeFireAt(expiresAt);
          final when = tz.TZDateTime.from(nudgeAt, tz.local);
          await _plugin.zonedSchedule(
            id: _expiryNudgeIdStart + nudgeSlot,
            title: 'Document expiry coming up',
            body:
                '$title expires in about ${WorkspaceDocumentExpiry.earlyNudgeDays} days. '
                'Set a plan to renew it.',
            scheduledDate: when,
            notificationDetails: _sounds.detailsForSystem(
              tone,
              vibrationEnabled: vibrationEnabled,
            ),
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            payload: openDocs,
          );
          nudgeSlot += 1;
        }
      }
    } catch (e) {
      debugPrint('workspace_local_notifications_expiry: $e');
    }
  }

  /// Exact when the OS allows it; otherwise inexact (still fires eventually).
  Future<AndroidScheduleMode> _alarmScheduleMode() async {
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final canExact = await android?.canScheduleExactNotifications();
      if (canExact == true) {
        return AndroidScheduleMode.exactAllowWhileIdle;
      }
    } catch (e) {
      debugPrint('workspace_exact_alarm_probe: $e');
    }
    return AndroidScheduleMode.inexactAllowWhileIdle;
  }
}
