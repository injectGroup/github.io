import 'dart:async';

import 'package:material_ui/material_ui.dart';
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

  Future<void> _onTap(AdminActivityNotice item) async {
    // Why: match member inbox — never block open on Firestore mark-read.
    if (item.isUnread) {
      // Why: mark-read is best-effort; never block or fail the open path.
      unawaited((() async {
        try {
          await _service.markRead(item.id);
        } catch (_) {}
      })());
    }
    final link = item.deepLink.trim();
    // Why: await pop so AdminFocus destination pushes (customer dossier /
    // detail sheets) are not dropped while Navigator is still locked.
    await Navigator.of(context).maybePop();
    if (link.isEmpty) return;
    // Why: pass documentId / sourceId so the destination opens the exact row.
    AdminFocus.requestFromNotice(item);
  }

  Future<bool> _onSwipeMarkRead(AdminActivityNotice item) async {
    if (!item.isUnread) return true;
    try {
      await _service.markRead(item.id);
      return true;
    } catch (_) {
      if (mounted) {
        TopNoticeMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not mark as read.')),
        );
      }
      return false;
    }
  }

  Future<bool> _onSwipeDismiss(AdminActivityNotice item) async {
    try {
      await _service.dismiss(item.id);
      return true;
    } catch (_) {
      if (mounted) {
        TopNoticeMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not dismiss alert.')),
        );
      }
      return false;
    }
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
        // Why: inbox matches Profile — only unread rows; tap/swipe clear them.
        stream: _service.watchUnreadInbox(),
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
                  hideAfterFirstOpen: false,
                  child: Text(
                    'You are all caught up. Signups, payments, safety, '
                    'feedback, deletions, knowledge, partner activity, and '
                    'member Private AI replies will appear here.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
              ],
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              AppSectionCard(
                title: 'Inbox · ${items.length} unread',
                child: Column(
                  children: [
                    for (var i = 0; i < items.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      _AdminAlertTile(
                        item: items[i],
                        onTap: () => _onTap(items[i]),
                        onConfirmSwipe: (direction) async {
                          final item = items[i];
                          if (direction == DismissDirection.startToEnd) {
                            return _onSwipeMarkRead(item);
                          }
                          return _onSwipeDismiss(item);
                        },
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Tap to open · swipe right to mark read · swipe left to dismiss',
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
    required this.onConfirmSwipe,
  });

  final AdminActivityNotice item;
  final VoidCallback onTap;
  final Future<bool> Function(DismissDirection direction) onConfirmSwipe;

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

    return Dismissible(
      key: ValueKey(item.id),
      // Why: right = mark read (primary), left = dismiss for this user only.
      background: _SwipeBanner(
        alignment: Alignment.centerLeft,
        color: scheme.primaryContainer,
        foreground: scheme.onPrimaryContainer,
        icon: GudgideIcon.email,
        label: 'Read',
      ),
      secondaryBackground: _SwipeBanner(
        alignment: Alignment.centerRight,
        color: scheme.errorContainer,
        foreground: scheme.onErrorContainer,
        icon: GudgideIcon.delete,
        label: 'Dismiss',
      ),
      confirmDismiss: onConfirmSwipe,
      child: ListTile(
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
          style: const TextStyle(fontWeight: FontWeight.w700),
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
        trailing: AppIcon(GudgideIcon.circle, size: 10, color: unreadDot),
        onTap: onTap,
      ),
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

class _SwipeBanner extends StatelessWidget {
  const _SwipeBanner({
    required this.alignment,
    required this.color,
    required this.foreground,
    required this.icon,
    required this.label,
  });

  final Alignment alignment;
  final Color color;
  final Color foreground;
  final GudgideIcon icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: color,
      child: Align(
        alignment: alignment,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (alignment == Alignment.centerLeft) ...[
                AppIcon(icon, color: foreground, size: 20, forceSvg: true),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: TextStyle(
                    color: foreground,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ] else ...[
                Text(
                  label,
                  style: TextStyle(
                    color: foreground,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 8),
                AppIcon(icon, color: foreground, size: 20, forceSvg: true),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
