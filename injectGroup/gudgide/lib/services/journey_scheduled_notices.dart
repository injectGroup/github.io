import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:gudgide/core/notification_sounds.dart';
import 'package:gudgide/features/notifications/notification_open.dart';
import 'package:gudgide/services/device_os_notifications.dart';
import 'package:gudgide/services/notification_sound_service.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// One durable Journey / ACT reminder mirrored under
/// `journeys/{uid}/scheduledNotices/{id}` for reinstall reconcile.
class JourneyScheduledNotice {
  const JourneyScheduledNotice({
    required this.id,
    required this.title,
    required this.body,
    required this.fireAt,
    this.deepLink = 'journey.overview',
    this.source = 'journey',
  });

  final String id;
  final String title;
  final String body;
  final DateTime fireAt;
  final String deepLink;
  final String source;

  factory JourneyScheduledNotice.fromFirestore(
    String id,
    Map<String, dynamic> data,
  ) {
    DateTime fire;
    final raw = data['fireAt'];
    if (raw is Timestamp) {
      fire = raw.toDate();
    } else if (raw is DateTime) {
      fire = raw;
    } else if (raw is String) {
      fire = DateTime.tryParse(raw) ?? DateTime.now().toUtc();
    } else {
      fire = DateTime.now().toUtc();
    }
    return JourneyScheduledNotice(
      id: id,
      title: '${data['title'] ?? 'gudgide reminder'}'.trim(),
      body: '${data['body'] ?? ''}'.trim(),
      fireAt: fire.toUtc(),
      deepLink: '${data['deepLink'] ?? 'journey.overview'}'.trim(),
      source: '${data['source'] ?? 'journey'}'.trim(),
    );
  }

  Map<String, dynamic> toFirestore() => {
        'id': id,
        'title': title,
        'body': body,
        'fireAt': Timestamp.fromDate(fireAt.toUtc()),
        'deepLink': deepLink,
        'source': source,
        'updatedAt': FieldValue.serverTimestamp(),
      };
}

/// Reconcile server-mirrored Journey notices onto the device (JRN-001 P1).
///
/// Why: Workspace locals alone are wiped on reinstall; this band restores
/// ACT / Between Stages reminders from Firestore without FCM for routine.
class JourneyScheduledNotices {
  JourneyScheduledNotices({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;
  final NotificationSoundService _sounds = NotificationSoundService(
    plugin: DeviceOsNotifications.sharedPlugin,
  );

  /// Dedicated local-notification id band (avoid Workspace 1–179).
  static const int idStart = 500;
  static const int idEnd = 539;

  CollectionReference<Map<String, dynamic>> _col(String uid) =>
      _db.collection('journeys').doc(uid).collection('scheduledNotices');

  Future<List<JourneyScheduledNotice>> load(String uid) async {
    final snap = await _col(uid).limit(40).get();
    return [
      for (final d in snap.docs)
        JourneyScheduledNotice.fromFirestore(d.id, d.data()),
    ];
  }

  Future<void> upsert(String uid, JourneyScheduledNotice notice) async {
    await _col(uid).doc(notice.id).set(
          notice.toFirestore(),
          SetOptions(merge: true),
        );
  }

  Future<void> delete(String uid, String id) async {
    await _col(uid).doc(id).delete();
  }

  /// Cancel local band + reschedule future notices from Firestore.
  Future<void> reconcileOnDevice(
    String uid, {
    required bool notificationsEnabled,
  }) async {
    if (kIsWeb) return;
    try {
      tz_data.initializeTimeZones();
    } catch (_) {}
    final plugin = DeviceOsNotifications.sharedPlugin;
    for (var id = idStart; id <= idEnd; id++) {
      await plugin.cancel(id: id);
    }
    if (!notificationsEnabled) return;

    await _sounds.ensureChannels(
      messageTone: GudgideNotificationSound.messageDefault,
      systemTone: GudgideNotificationSound.systemDefault,
    );

    final notices = await load(uid);
    final now = DateTime.now().toUtc();
    var slot = 0;
    for (final n in notices) {
      if (!n.fireAt.isAfter(now)) continue;
      if (slot >= (idEnd - idStart + 1)) break;
      final localId = idStart + slot;
      slot += 1;
      final when = tz.TZDateTime.from(n.fireAt, tz.UTC);
      final payload = encodeOsNotificationPayload(
        NotificationOpenTarget(
          deepLink: n.deepLink,
          title: n.title,
          body: n.body,
        ),
      );
      try {
        await plugin.zonedSchedule(
          id: localId,
          title: n.title,
          body: n.body.isEmpty ? 'Open gudgide' : n.body,
          scheduledDate: when,
          notificationDetails: _sounds.detailsForSystem(
            GudgideNotificationSound.systemDefault,
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: payload,
        );
      } catch (e) {
        debugPrint('journey_scheduled_notice_local: $e');
      }
    }
  }
}
