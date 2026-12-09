import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/app_nav_scope.dart';
import 'package:gudgide/core/profile_gate_notices.dart';
import 'package:gudgide/features/journey/journey_focus.dart';
import 'package:gudgide/features/notifications/notification_models.dart';
import 'package:gudgide/services/community_chat_service.dart';

/// Exact destination for an inbox or OS notification tap.
///
/// Why: deepLink stays a catalog id; optional room/message/day/doc ids let the
/// shell land on the alert's item instead of only the parent tab.
@immutable
class NotificationOpenTarget {
  const NotificationOpenTarget({
    this.notificationId,
    this.deepLink,
    this.roomId,
    this.messageId,
    this.calendarDay,
    this.documentId,
    this.journeyTaskKey,
    this.openPrivateAi = false,
    this.alarm = false,
    this.title,
    this.body,
  });

  final String? notificationId;
  final String? deepLink;
  final String? roomId;
  final String? messageId;

  /// Date-only day for Workspace Calendar reminders (local civil date).
  final DateTime? calendarDay;

  /// Vault document id for Documents expiry reminders.
  final String? documentId;

  /// Journey task key from `journey_revise_*` / `verified_*` / `freeze_*`.
  final String? journeyTaskKey;

  /// When true, focus the signed-in member's Private AI room (HITL alerts).
  final bool openPrivateAi;

  /// When true, open [ReminderAlarmLaunch] before the deep link.
  final bool alarm;

  /// Short headline shown on the full-screen alarm (optional).
  final String? title;

  /// Supporting line on the full-screen alarm (optional).
  final String? body;

  bool get hasRoute {
    final link = deepLink?.trim() ?? '';
    return link.isNotEmpty;
  }

  bool get hasChatTarget {
    final room = roomId?.trim() ?? '';
    return room.isNotEmpty || openPrivateAi;
  }

  factory NotificationOpenTarget.fromAppNotification(AppNotification item) {
    final enriched = enrichNotificationOpenFromSourceId(
      deepLink: item.deepLink,
      sourceId: item.sourceId,
      roomId: item.targetRoomId,
      messageId: item.targetMessageId,
    );
    return NotificationOpenTarget(
      notificationId: item.id,
      deepLink: enriched.deepLink ?? item.deepLink,
      roomId: enriched.roomId,
      messageId: enriched.messageId,
      calendarDay: enriched.calendarDay,
      documentId: enriched.documentId,
      journeyTaskKey: enriched.journeyTaskKey,
      openPrivateAi: enriched.openPrivateAi,
    );
  }
}

/// Parse legacy inbox `sourceId` into exact-open fields (no schema migration).
NotificationOpenTarget enrichNotificationOpenFromSourceId({
  String? deepLink,
  String? sourceId,
  String? roomId,
  String? messageId,
  DateTime? calendarDay,
  String? documentId,
}) {
  final src = sourceId?.trim() ?? '';
  var day = calendarDay;
  var journeyKey = journeyTaskKeyFromSourceId(src);
  var openPrivateAi = false;

  if (src.startsWith('workspace_missed_') && day == null) {
    day = _parseIsoDay(src.substring('workspace_missed_'.length));
  }
  if (src.startsWith('falling_behind_') && day == null) {
    day = _parseIsoDay(src.substring('falling_behind_'.length));
  }
  // Why: HITL alerts deep-link to chat.home without a room — open Private AI.
  if (src.startsWith('escalation_')) {
    openPrivateAi = true;
  }

  return NotificationOpenTarget(
    deepLink: deepLink,
    roomId: roomId,
    messageId: messageId,
    calendarDay: day,
    documentId: documentId,
    journeyTaskKey: journeyKey,
    openPrivateAi: openPrivateAi,
  );
}

DateTime? _parseIsoDay(String raw) {
  final text = raw.trim();
  final parts = text.split('-');
  if (parts.length != 3) return null;
  final y = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  final d = int.tryParse(parts[2]);
  if (y == null || m == null || d == null) return null;
  return DateTime(y, m, d);
}

/// Pending OS / cold-start notification tap. Consumed by [AppShell] once the
/// member shell is ready (same pattern as [ChatFocus]).
abstract final class NotificationLaunch {
  static final ValueNotifier<NotificationOpenTarget?> pending =
      ValueNotifier<NotificationOpenTarget?>(null);

  static void request(NotificationOpenTarget target) {
    if (!target.hasRoute && !target.hasChatTarget) {
      return;
    }
    pending.value = target;
  }

  static NotificationOpenTarget? take() {
    final next = pending.value;
    pending.value = null;
    return next;
  }

  /// Drop a queued soft open without navigating (account switch / first-run).
  static void clear() {
    pending.value = null;
  }
}

/// Full-screen Workspace reminder alarm session (ring until swipe-to-open).
abstract final class ReminderAlarmLaunch {
  static final ValueNotifier<NotificationOpenTarget?> pending =
      ValueNotifier<NotificationOpenTarget?>(null);

  /// True while [ReminderAlarmScreen] is on screen — drops duplicate fires.
  static bool presenting = false;

  static void request(NotificationOpenTarget target) {
    if (!target.alarm) return;
    if (!target.hasRoute && !target.hasChatTarget) return;
    // Why: while a full-screen alarm is up, queue at most one follow-up
    // (OS tap + in-app watch can race). AppShell drains after dismiss.
    if (presenting) {
      pending.value ??= target;
      return;
    }
    pending.value = target;
  }

  static NotificationOpenTarget? take() {
    final next = pending.value;
    pending.value = null;
    return next;
  }

  /// Drop a queued alarm without presenting (account switch / first-run).
  static void clear() {
    pending.value = null;
  }
}

/// Routes an OS payload to alarm session or soft deep link.
void routeOsNotificationOpen(NotificationOpenTarget target) {
  if (target.alarm) {
    ReminderAlarmLaunch.request(target);
    return;
  }
  NotificationLaunch.request(target);
}

/// Compact JSON for `flutter_local_notifications` payloads (size-capped OS).
String encodeOsNotificationPayload(NotificationOpenTarget target) {
  final map = <String, String>{};
  final id = target.notificationId?.trim();
  final deepLink = target.deepLink?.trim();
  final roomId = target.roomId?.trim();
  final messageId = target.messageId?.trim();
  final documentId = target.documentId?.trim();
  final title = target.title?.trim();
  final body = target.body?.trim();
  final day = target.calendarDay;
  if (id != null && id.isNotEmpty) map['id'] = id;
  if (deepLink != null && deepLink.isNotEmpty) map['d'] = deepLink;
  if (roomId != null && roomId.isNotEmpty) map['r'] = roomId;
  if (messageId != null && messageId.isNotEmpty) map['m'] = messageId;
  if (documentId != null && documentId.isNotEmpty) map['g'] = documentId;
  if (title != null && title.isNotEmpty) map['t'] = title;
  if (body != null && body.isNotEmpty) map['b'] = body;
  if (target.alarm) map['a'] = '1';
  if (day != null) {
    map['c'] =
        '${day.year.toString().padLeft(4, '0')}-'
        '${day.month.toString().padLeft(2, '0')}-'
        '${day.day.toString().padLeft(2, '0')}';
  }
  return jsonEncode(map);
}

/// Parses an OS payload; returns null when empty or malformed.
NotificationOpenTarget? decodeOsNotificationPayload(String? raw) {
  final text = raw?.trim() ?? '';
  if (text.isEmpty) return null;
  try {
    final decoded = jsonDecode(text);
    if (decoded is! Map) return null;
    String? pick(String key) {
      final value = decoded[key]?.toString().trim() ?? '';
      return value.isEmpty ? null : value;
    }

    DateTime? day;
    final dayRaw = pick('c');
    if (dayRaw != null) {
      final parts = dayRaw.split('-');
      if (parts.length == 3) {
        final y = int.tryParse(parts[0]);
        final m = int.tryParse(parts[1]);
        final d = int.tryParse(parts[2]);
        if (y != null && m != null && d != null) {
          day = DateTime(y, m, d);
        }
      }
    }

    final target = NotificationOpenTarget(
      notificationId: pick('id'),
      deepLink: pick('d'),
      roomId: pick('r'),
      messageId: pick('m'),
      documentId: pick('g'),
      calendarDay: day,
      alarm: pick('a') == '1',
      title: pick('t'),
      body: pick('b'),
    );
    if (!target.hasRoute && !target.hasChatTarget) {
      return null;
    }
    return target;
  } catch (_) {
    return null;
  }
}

/// Sets [ChatFocus] / [JourneyFocus] when the alert points at an exact item,
/// then opens the catalog deep link (tab / sheet).
Future<void> openNotificationDestination(
  BuildContext context,
  NotificationOpenTarget target,
) async {
  final link = target.deepLink?.trim() ?? '';
  var roomId = target.roomId?.trim();
  final messageId = target.messageId?.trim();
  final journeyKey = target.journeyTaskKey?.trim();
  final opensChat = link.isEmpty || link.startsWith('chat.');
  final session = AppNavController.active?.session;
  final selfUid = FirebaseAuth.instance.currentUser?.uid.trim() ?? '';

  if (journeyKey != null && journeyKey.isNotEmpty) {
    JourneyFocus.request(journeyKey);
  }

  // Why: HITL / handoff alerts store escalation_* without a room target.
  if (target.openPrivateAi &&
      (roomId == null || roomId.isEmpty) &&
      selfUid.isNotEmpty) {
    roomId = privateAiRoomIdFor(selfUid);
  }

  // Why: Chat `_switchRoom` remaps every `pai_*` to the signed-in user. Staff
  // must open another member's Private AI via Admin → customer profile chat.
  if (opensChat && roomId != null && roomId.isNotEmpty) {
    final ownerUid = privateAiOwnerUid(roomId);
    final isForeignPrivateAi = ownerUid != null &&
        selfUid.isNotEmpty &&
        ownerUid != selfUid;
    if (isForeignPrivateAi && session != null && session.isAdmin) {
      await openAppNavTarget(
        context,
        'admin.customer.$ownerUid.privateAi',
      );
      return;
    }
  }
  // Why: community rooms are Firestore-denied under identity < 100 — prompt
  // with a TopNotice so members notice (transcript nudges are easy to miss).
  if (opensChat &&
      roomId != null &&
      roomId.isNotEmpty &&
      session != null &&
      ProfileGateNotices.isGated(session)) {
    ProfileGateNotices.show(
      context,
      session: session,
      reason: ProfileGateReason.openNotification,
    );
  } else if (opensChat && roomId != null && roomId.isNotEmpty) {
    ChatFocus.pending.value = ChatMessageTarget(
      roomId: roomId,
      messageId: messageId,
    );
  }
  if (link.isEmpty) {
    if (roomId != null && roomId.isNotEmpty) {
      await openAppNavTarget(context, 'chat.home');
    }
    return;
  }
  await openAppNavTarget(
    context,
    link,
    calendarDay: target.calendarDay,
    documentId: target.documentId,
  );
}

/// Inbox row tap — mark-read is the caller's job.
Future<void> openAppNotification(
  BuildContext context,
  AppNotification item,
) {
  return openNotificationDestination(
    context,
    NotificationOpenTarget.fromAppNotification(item),
  );
}
