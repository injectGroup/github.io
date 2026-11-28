import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:gudgide/features/notifications/notification_open.dart';
import 'package:gudgide/services/device_os_notifications.dart';

/// Registers for FCM and persists device tokens for closed-app APNs/Android push.
///
/// Why: local `flutter_local_notifications` cannot wake a force-quit app when
/// someone mentions you — only a remote push from Functions → FCM → APNs can.
class FcmPushService {
  FcmPushService({
    FirebaseMessaging? messaging,
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _messaging = messaging ?? FirebaseMessaging.instance,
        _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseMessaging _messaging;
  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  static bool _handlersBound = false;

  /// Call once after Firebase.initializeApp (mobile only).
  Future<void> start() async {
    if (kIsWeb) return;
    if (defaultTargetPlatform != TargetPlatform.iOS &&
        defaultTargetPlatform != TargetPlatform.android) {
      return;
    }

    await DeviceOsNotifications.instance.ensureInitialized();
    // Why: focused window already uses in-app tone + gold strip — do not also
    // park an FCM banner/list row in Notification Center while active.
    await _messaging.setForegroundNotificationPresentationOptions(
      alert: false,
      badge: true,
      sound: false,
    );

    final settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );
    if (settings.authorizationStatus == AuthorizationStatus.denied) {
      debugPrint('fcm_permission_denied');
      return;
    }

    if (defaultTargetPlatform == TargetPlatform.iOS) {
      // Why: APNs token must exist before FCM getToken on iOS.
      await _messaging.getAPNSToken();
    }

    _bindHandlers();
    await _persistToken(await _messaging.getToken());
    _messaging.onTokenRefresh.listen(_persistToken);
  }

  void _bindHandlers() {
    if (_handlersBound) return;
    _handlersBound = true;

    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      // Why: foreground — OS may still present via setForegroundNotification…
      // on iOS; also route data so deep links stay consistent.
      _routeFromData(message.data);
    });

    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      _routeFromData(message.data);
    });
  }

  /// Cold start: app launched from a killed-state notification tap.
  Future<void> consumeInitialMessage() async {
    if (kIsWeb) return;
    try {
      final initial = await _messaging.getInitialMessage();
      if (initial != null) _routeFromData(initial.data);
    } catch (e) {
      debugPrint('fcm_initial_message_failed: ${e.runtimeType}');
    }
  }

  void _routeFromData(Map<String, dynamic> data) {
    final deepLink = '${data['deepLink'] ?? ''}'.trim();
    final roomId = '${data['roomId'] ?? ''}'.trim();
    final messageId = '${data['messageId'] ?? ''}'.trim();
    final notificationId = '${data['notificationId'] ?? ''}'.trim();
    if (deepLink.isEmpty && roomId.isEmpty) return;
    NotificationLaunch.request(
      NotificationOpenTarget(
        notificationId: notificationId.isEmpty ? null : notificationId,
        deepLink: deepLink.isEmpty ? 'chat.home' : deepLink,
        roomId: roomId.isEmpty ? null : roomId,
        messageId: messageId.isEmpty ? null : messageId,
      ),
    );
  }

  Future<void> _persistToken(String? token) async {
    final value = token?.trim() ?? '';
    final uid = _auth.currentUser?.uid;
    if (value.isEmpty || uid == null) return;
    final id = sha256.convert(utf8.encode(value)).toString().substring(0, 40);
    try {
      await _db.collection('users').doc(uid).collection('fcmTokens').doc(id).set({
        'token': value,
        'platform': defaultTargetPlatform.name,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('fcm_token_persist_failed: ${e.runtimeType}');
    }
  }
}

/// Background isolate entry — required by firebase_messaging on Android.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Why: notification payload already presents via APNs/FCM when app is killed;
  // keep handler registered so the plugin does not warn.
}
