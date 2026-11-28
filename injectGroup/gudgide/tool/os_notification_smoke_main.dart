import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:gudgide/services/device_os_notifications.dart';

/// One-shot iOS/Android smoke for live OS notifications.
///
/// Run:
/// `flutter run -d <ios-sim> -t tool/os_notification_smoke_main.dart`
///
/// Prints a single `OS_NOTIF_SMOKE_PASS` or `OS_NOTIF_SMOKE_FAIL:…` line.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const _SmokeApp());
}

class _SmokeApp extends StatefulWidget {
  const _SmokeApp();

  @override
  State<_SmokeApp> createState() => _SmokeAppState();
}

class _SmokeAppState extends State<_SmokeApp> {
  final _lines = <String>[];
  String _verdict = 'RUNNING';

  @override
  void initState() {
    super.initState();
    unawaited(_run());
  }

  void _log(String line) {
    debugPrint(line);
    if (!mounted) return;
    setState(() => _lines.add(line));
  }

  Future<void> _run() async {
    if (kIsWeb) {
      _finish(false, 'web_unsupported');
      return;
    }

    final os = DeviceOsNotifications.instance;
    try {
      await os.ensureInitialized();
      _log('init_ready');
    } catch (e) {
      _finish(false, 'init_failed:${e.runtimeType}');
      return;
    }

    final granted = await os.requestPermissions();
    _log('permission_granted=$granted');

    try {
      await const MethodChannel('gudgide/app_badge')
          .invokeMethod<void>('setBadgeCount', 7);
      _log('badge_channel_ok');
    } catch (e) {
      // Android has no handler — expected. Darwin must succeed.
      if (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS) {
        _finish(false, 'badge_channel_failed:${e.runtimeType}');
        return;
      }
      _log('badge_channel_skipped_android');
    }

    // Why: production skips shade while focused; smoke forces the away path.
    os.debugBackgroundedOverride = true;
    await os.onChatUnreadBump(
      unreadCount: 2,
      badgeTotal: 7,
      notificationsEnabled: true,
      vibrationEnabled: true,
      messageSoundId: 'tide',
      systemSoundId: 'haze',
      onChatTab: false,
    );
    os.debugBackgroundedOverride = null;
    _log('chat_bump_posted');

    // Let the OS deliver the local notification into the shade.
    await Future<void>.delayed(const Duration(milliseconds: 900));

    final plugin = DeviceOsNotifications.sharedPlugin;
    List<ActiveNotification> active = const [];
    List<PendingNotificationRequest> pending = const [];
    try {
      active = await plugin.getActiveNotifications();
      _log('active_count=${active.length}');
      for (final n in active.take(5)) {
        _log('active id=${n.id} title=${n.title} body=${n.body}');
      }
    } catch (e) {
      _log('active_query_failed:${e.runtimeType}');
    }
    try {
      pending = await plugin.pendingNotificationRequests();
      _log('pending_count=${pending.length}');
    } catch (e) {
      _log('pending_query_failed:${e.runtimeType}');
    }

    final chatHits = active.where((n) {
      final id = n.id ?? -1;
      final title = (n.title ?? '').toLowerCase();
      final body = (n.body ?? '').toLowerCase();
      return id >= 920000 ||
          title.contains('chat') ||
          body.contains('unread');
    }).toList();

    if (!granted &&
        (defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.android)) {
      // Still allow PASS if the OS delivered despite a falsey plugin bool
      // (some simulators return null/false after a prior grant).
      if (chatHits.isEmpty && active.isEmpty) {
        _finish(false, 'permission_denied_and_no_active_notification');
        return;
      }
    }

    if (chatHits.isEmpty && active.isEmpty) {
      _finish(
        false,
        'no_active_notification_after_bump(pending=${pending.length})',
      );
      return;
    }

    _finish(true, 'active=${active.length};chatHits=${chatHits.length}');
  }

  void _finish(bool ok, String detail) {
    final line = ok
        ? 'OS_NOTIF_SMOKE_PASS detail=$detail'
        : 'OS_NOTIF_SMOKE_FAIL:$detail';
    debugPrint(line);
    // ignore: avoid_print
    print(line);
    if (!mounted) return;
    setState(() => _verdict = line);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        backgroundColor: const Color(0xFF101820),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _verdict,
                  style: TextStyle(
                    color: _verdict.startsWith('OS_NOTIF_SMOKE_PASS')
                        ? const Color(0xFF7DFFB3)
                        : _verdict.startsWith('OS_NOTIF_SMOKE_FAIL')
                            ? const Color(0xFFFF8F8F)
                            : Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: ListView(
                    children: [
                      for (final line in _lines)
                        Text(
                          line,
                          style: const TextStyle(
                            color: Color(0xFFD7DEE7),
                            fontSize: 13,
                            height: 1.35,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
