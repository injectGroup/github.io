import 'package:flutter/material.dart';
import 'package:gudgide/core/app_nav_scope.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/features/notifications/notification_models.dart';
import 'package:gudgide/services/community_chat_service.dart';
import 'package:gudgide/services/notification_service.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// Durable in-app inbox opened from the Profile bell.
class NotificationsScreen extends StatefulWidget {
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
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late final NotificationInboxClient _service =
      widget.service ?? NotificationService();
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

  Future<void> _onTap(AppNotification item) async {
    if (item.isUnread) {
      try {
        await _service.markRead(item.id);
      } catch (_) {
        // Still allow navigation if mark-read fails.
      }
    }
    final link = item.deepLink?.trim();
    if (link == null || link.isEmpty || !mounted) return;
    // Why: set before routing so the Chat tab (possibly already mounted) picks
    // up the exact message as soon as it is ready.
    final roomId = item.targetRoomId;
    final messageId = item.targetMessageId;
    final opensChat = link == 'chat.home';
    if (opensChat && roomId != null && messageId != null) {
      ChatFocus.pending.value = ChatMessageTarget(
        roomId: roomId,
        messageId: messageId,
      );
    }
    await openAppNavTarget(context, link);
  }

  Future<bool> _onSwipeMarkRead(AppNotification item) async {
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

  Future<bool> _onSwipeDelete(AppNotification item) async {
    try {
      await _service.deleteIds([item.id]);
      return true;
    } catch (_) {
      if (mounted) {
        TopNoticeMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not delete notification.')),
        );
      }
      return false;
    }
  }

  Future<void> _onRefresh() async {
    final svc = _service;
    if (svc is NotificationService) {
      try {
        await svc.loadInboxOnce();
      } catch (_) {
        if (mounted) {
          TopNoticeMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not refresh notifications.')),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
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
      body: StreamBuilder<List<AppNotification>>(
        stream: _service.watchInbox(),
        builder: (context, snap) {
          if (snap.hasError) {
            return RefreshIndicator(
              onRefresh: _onRefresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  SizedBox(
                    height: MediaQuery.sizeOf(context).height * 0.4,
                    child: Center(
                      child: Text(
                        'Could not load notifications.',
                        style: TextStyle(color: scheme.error),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }
          final all = snap.data;
          if (all == null) {
            return const Center(child: CircularProgressIndicator());
          }
          // Why: unread (red) rows leave the section once marked read or deleted.
          final items = all.where((e) => e.isUnread).toList();
          if (items.isEmpty) {
            return RefreshIndicator(
              onRefresh: _onRefresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                children: [
                  AppSectionIntro(
                    title: 'Inbox',
                    // Why: empty-state status must stay visible every visit.
                    hideAfterFirstOpen: false,
                    child: Text(
                      'You are all caught up. Journey, Workspace, dossier, and trust '
                      'updates will appear here.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: _onRefresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                AppSectionCard(
                  title: 'Inbox',
                  child: Column(
                    children: [
                      for (var i = 0; i < items.length; i++) ...[
                        if (i > 0) const Divider(height: 1),
                        _NotificationTile(
                          item: items[i],
                          onTap: () => _onTap(items[i]),
                          onConfirmSwipe: (direction) async {
                            final item = items[i];
                            if (direction == DismissDirection.startToEnd) {
                              return _onSwipeMarkRead(item);
                            }
                            return _onSwipeDelete(item);
                          },
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Swipe right to mark read · swipe left to delete',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({
    required this.item,
    required this.onTap,
    required this.onConfirmSwipe,
  });

  final AppNotification item;
  final VoidCallback onTap;
  final Future<bool> Function(DismissDirection direction) onConfirmSwipe;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final when = item.createdAt;
    final timeLabel = when == null
        ? ''
        : MaterialLocalizations.of(context).formatShortDate(when.toLocal());

    return Dismissible(
      key: ValueKey(item.id),
      // Why: right = mark read (primary), left = delete (error).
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
        label: 'Delete',
      ),
      confirmDismiss: onConfirmSwipe,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        leading: CircleAvatar(
          backgroundColor: scheme.primaryContainer,
          child: AppIcon(
            GudgideIcon.notifications,
            size: 20,
            color: scheme.onPrimaryContainer,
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
        trailing: AppIcon(GudgideIcon.circle, size: 10, color: scheme.error),
        onTap: onTap,
      ),
    );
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
