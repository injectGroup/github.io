import 'package:material_ui/material_ui.dart';
import 'package:gudgide/features/notifications/notifications_inbox_body.dart';
import 'package:gudgide/services/notification_service.dart';

/// Full-screen inbox for deep links (`profile.notifications`) and Help.
///
/// Everyday access is the shell gold strip pull-down; this route remains for
/// catalog / AppNav targets.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({
    super.key,
    this.service,
  });

  final NotificationInboxClient? service;

  static Future<void> open(
    BuildContext context, {
    NotificationInboxClient? service,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NotificationsScreen(service: service),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
      ),
      body: NotificationsInboxBody(service: service),
    );
  }
}
