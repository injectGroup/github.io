import 'package:flutter/material.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/features/admin/admin_focus.dart';
import 'package:gudgide/services/admin_notification_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// Admin alerts inbox — pushed full screen from the Admin bell (Profile pattern).
class AdminNotificationsScreen extends StatefulWidget {
  const AdminNotificationsScreen({super.key, this.service});

  final AdminNotificationService? service;

  static Future<void> open(
    BuildContext context, {
    AdminNotificationService? service,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AdminNotificationsScreen(service: service),
      ),
    );
  }

  @override
  State<AdminNotificationsScreen> createState() =>
      _AdminNotificationsScreenState();
}

class _AdminNotificationsScreenState extends State<AdminNotificationsScreen> {
  late final AdminNotificationService _service =
      widget.service ?? AdminNotificationService();
  bool _markingAll = false;

  Future<void> _markAll() async {
    if (_markingAll) return;
    setState(() => _markingAll = true);
    try {
      await _service.markAllRead();
    } catch (_) {
      if (mounted) {
        TopNoticeMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not mark all as read.')),
        );
      }
    } finally {
      if (mounted) setState(() => _markingAll = false);
    }
  }

  void _onTap(AdminActivityNotice item) {
    final link = item.deepLink.trim();
    Navigator.of(context).pop();
    if (link.isEmpty) return;
    AdminFocus.requestDeepLink(link);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Alerts'),
        actions: [
          TextButton(
            onPressed: _markingAll ? null : _markAll,
            child: _markingAll
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Mark all read'),
          ),
        ],
      ),
      body: StreamBuilder<List<AdminActivityNotice>>(
        // Why: show every attention-required change (not only post-watermark
        // unread) so Mark all read never hides open Safety/Knowledge work.
        stream: _service.watchInbox(),
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Could not load alerts.',
                  style: TextStyle(color: scheme.error),
                ),
              ),
            );
          }
          final items = snap.data;
          if (items == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (items.isEmpty) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                AppSectionIntro(
                  title: 'Inbox',
                  child: Text(
                    'You are all caught up. Signups, payments, safety, '
                    'feedback, deletions, knowledge, and partner activity '
                    'will appear here.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
              ],
            );
          }
          final unreadCount = items.where((n) => n.isUnread).length;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              AppSectionCard(
                title: unreadCount > 0
                    ? 'Inbox · $unreadCount unread'
                    : 'Inbox',
                child: Column(
                  children: [
                    for (var i = 0; i < items.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      _AdminAlertTile(
                        item: items[i],
                        onTap: () => _onTap(items[i]),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Tap an alert to open the exact Admin place',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _AdminAlertTile extends StatelessWidget {
  const _AdminAlertTile({
    required this.item,
    required this.onTap,
  });

  final AdminActivityNotice item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final when = item.createdAt;
    final timeLabel = when == null
        ? ''
        : MaterialLocalizations.of(context).formatShortDate(when.toLocal());
    final isDeletion = item.type.contains('deletion');
    final isComplaintPriority =
        item.priority == 'high' || item.title.toLowerCase().contains('complaint');
    // Why: normal deletions stay orange priority alerts; complaints stay red.
    final avatarFill = isDeletion
        ? (isComplaintPriority
            ? scheme.errorContainer
            : GudGideColors.warning.withValues(alpha: 0.55))
        : scheme.primaryContainer;
    final avatarOn = isDeletion
        ? (isComplaintPriority ? scheme.onErrorContainer : scheme.onSurface)
        : scheme.onPrimaryContainer;
    final unreadDot = isDeletion && !isComplaintPriority
        ? GudGideColors.warning
        : scheme.error;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      leading: CircleAvatar(
        backgroundColor: avatarFill,
        child: AppIcon(
          _iconFor(item.type),
          size: 20,
          color: avatarOn,
          forceSvg: true,
        ),
      ),
      title: Text(
        item.title,
        style: TextStyle(
          fontWeight: item.isUnread ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 2),
          Text(item.body),
          if (timeLabel.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              timeLabel,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
          ],
        ],
      ),
      trailing: item.isUnread
          ? AppIcon(GudgideIcon.circle, size: 10, color: unreadDot)
          : null,
      onTap: onTap,
    );
  }

  GudgideIcon _iconFor(String type) {
    if (type.contains('flag') || type.contains('moderation')) {
      return GudgideIcon.flag;
    }
    if (type.contains('feedback')) return GudgideIcon.feedback;
    if (type.contains('deletion')) return GudgideIcon.personOff;
    if (type.contains('report')) return GudgideIcon.warning;
    if (type.contains('knowledge')) return GudgideIcon.document;
    if (type.contains('partner')) return GudgideIcon.handshake;
    if (type.contains('keyword') || type.contains('cluster')) {
      return GudgideIcon.insights;
    }
    if (type.contains('invite') || type.contains('team')) {
      return GudgideIcon.groups;
    }
    if (type.contains('signup') || type.contains('register')) {
      return GudgideIcon.personAdd;
    }
    if (type.contains('payment') || type.contains('subscription')) {
      return GudgideIcon.premium;
    }
    return GudgideIcon.notifications;
  }
}
