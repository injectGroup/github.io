import 'package:flutter/material.dart';
import 'package:gudgide/features/admin/admin_focus.dart';
import 'package:gudgide/services/admin_notification_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// Admin notification center — activity feed with deep-links into modules.
class AdminNotificationsPanel extends StatefulWidget {
  const AdminNotificationsPanel({super.key, this.service});

  final AdminNotificationService? service;

  @override
  State<AdminNotificationsPanel> createState() =>
      _AdminNotificationsPanelState();
}

class _AdminNotificationsPanelState extends State<AdminNotificationsPanel> {
  late final AdminNotificationService _service =
      widget.service ?? AdminNotificationService();
  bool _marking = false;

  Future<void> _markAll() async {
    if (_marking) return;
    setState(() => _marking = true);
    try {
      await _service.markAllRead();
      if (mounted) {
        TopNoticeMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Marked admin notifications read')),
        );
      }
    } catch (_) {
      if (mounted) {
        TopNoticeMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not mark as read')),
        );
      }
    } finally {
      if (mounted) setState(() => _marking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppSectionCard(
      title: 'Admin notification center',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Safety, feedback, deletions, knowledge, and partner activity land '
            'here. Tap an item to open the exact Admin place.',
            style: theme.textTheme.bodyMedium,
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: _marking ? null : _markAll,
              child: Text(_marking ? 'Marking…' : 'Mark all read'),
            ),
          ),
          StreamBuilder<List<AdminActivityNotice>>(
            stream: _service.watchInbox(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Text('Could not load: ${snapshot.error}');
              }
              if (!snapshot.hasData) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final items = snapshot.data!;
              if (items.isEmpty) {
                return const Text('No admin notifications yet');
              }
              return Column(
                children: [
                  for (final n in items)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      isThreeLine: true,
                      leading: Icon(_iconFor(n.type)),
                      title: Text(n.title),
                      subtitle: Text(
                        [
                          n.body,
                          if (n.createdAt != null)
                            n.createdAt!.toIso8601String(),
                          n.deepLink,
                        ].join('\n'),
                      ),
                      trailing: const Icon(Icons.arrow_forward),
                      onTap: () => AdminFocus.requestDeepLink(n.deepLink),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  IconData _iconFor(String type) {
    if (type.contains('flag') || type.contains('moderation')) {
      return Icons.flag_outlined;
    }
    if (type.contains('feedback')) return Icons.feedback_outlined;
    if (type.contains('deletion')) return Icons.person_off_outlined;
    if (type.contains('report')) return Icons.report_outlined;
    if (type.contains('knowledge')) return Icons.menu_book_outlined;
    if (type.contains('partner')) return Icons.handshake_outlined;
    if (type.contains('keyword') || type.contains('cluster')) {
      return Icons.insights_outlined;
    }
    if (type.contains('invite') || type.contains('team')) {
      return Icons.groups_outlined;
    }
    return Icons.notifications_outlined;
  }
}
