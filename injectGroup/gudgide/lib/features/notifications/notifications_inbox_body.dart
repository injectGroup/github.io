import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/notifications/notification_models.dart';
import 'package:gudgide/features/notifications/notification_open.dart';
import 'package:gudgide/services/notification_service.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/profile_photo_avatar.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// Shared unread inbox list for the gold dropdown and full-screen deep link.
class NotificationsInboxBody extends StatefulWidget {
  const NotificationsInboxBody({
    super.key,
    this.service,
    this.compact = false,
    this.goldSheet = false,
    this.onItemOpened,
    this.onUnreadCount,
    this.exposeMarkAll,
  });

  final NotificationInboxClient? service;

  /// Tighter padding for the shell dropdown.
  final bool compact;

  /// Solid gold list — full-width rows, no white cards / Inbox label.
  final bool goldSheet;

  /// Called before opening a row (gold sheet closes the overlay).
  ///
  /// Why: the sheet is a root-navigator dialog — popping it disposes this
  /// body's context, so navigation must not depend on that context afterward.
  final VoidCallback? onItemOpened;

  /// Reports current unread length so the sheet can size itself.
  final ValueChanged<int>? onUnreadCount;

  /// Lets the parent (gold sheet header) bind Mark as read.
  final ValueChanged<Future<void> Function()>? exposeMarkAll;

  @override
  State<NotificationsInboxBody> createState() => NotificationsInboxBodyState();
}

class NotificationsInboxBodyState extends State<NotificationsInboxBody> {
  late final NotificationInboxClient _service =
      widget.service ?? NotificationService();
  bool _markingAll = false;

  /// Ids hidden while `deleteNotifications` runs (Functions-only delete).
  final Set<String> _pendingDeletedIds = <String>{};

  @override
  void initState() {
    super.initState();
    widget.exposeMarkAll?.call(markAllRead);
  }

  @override
  void didUpdateWidget(covariant NotificationsInboxBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.exposeMarkAll != widget.exposeMarkAll) {
      widget.exposeMarkAll?.call(markAllRead);
    }
  }

  Future<void> markAllRead() async {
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

  bool get isMarkingAll => _markingAll;

  Future<void> _onTap(AppNotification item) async {
    _openNotification(item);
  }

  /// Mark read (best-effort) and navigate to the notification origin.
  ///
  /// Shared by tap and swipe-right so both land on the same destination.
  void _openNotification(AppNotification item) {
    if (item.isUnread) {
      // Why: mark-read is optimistic + background callable; never block open.
      unawaited(_service.markRead(item.id));
    }
    final target = NotificationOpenTarget.fromAppNotification(item);
    // Why: gold dropdown pops via [onItemOpened] first. That disposes this
    // route's context, and shell `openAppNavTarget` uses rootNavigator:false
    // so it cannot pop a root dialog. Hand off to [NotificationLaunch] so
    // AppShell opens Chat (and ChatFocus) with a live shell context — same
    // path as an OS notification tap.
    if (widget.onItemOpened != null) {
      widget.onItemOpened!();
      NotificationLaunch.request(target);
      return;
    }
    unawaited(openNotificationDestination(context, target));
  }

  Future<bool> _onSwipeOpen(AppNotification item) async {
    // Why: return true immediately so Dismissible does not hang mid-swipe
    // waiting on Firestore/callables; open uses the same path as tap.
    _openNotification(item);
    return true;
  }

  Future<bool> _onSwipeDelete(AppNotification item) async {
    // Why: hide the row now; delete is Functions-only and must not block the
    // dismiss animation. On failure, restore the id so the stream shows it.
    setState(() => _pendingDeletedIds.add(item.id));
    unawaited(() async {
      try {
        await _service.deleteIds([item.id]);
        if (!mounted) return;
        setState(() => _pendingDeletedIds.remove(item.id));
      } catch (_) {
        if (!mounted) return;
        setState(() => _pendingDeletedIds.remove(item.id));
        TopNoticeMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not delete notification.')),
        );
      }
    }());
    return true;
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
    final goldMode = widget.goldSheet;
    final onGold = GudGideColors.primaryBackground;
    final pad = goldMode
        ? EdgeInsets.zero
        : widget.compact
            ? const EdgeInsets.fromLTRB(12, 4, 12, 12)
            : const EdgeInsets.fromLTRB(16, 8, 16, 28);

    final markAll = TextButton(
      onPressed: _markingAll ? null : markAllRead,
      child: _markingAll
          ? SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: goldMode ? onGold : null,
              ),
            )
          : Text(
              'Mark all read',
              style: goldMode ? TextStyle(color: onGold) : null,
            ),
    );

    return StreamBuilder<List<AppNotification>>(
      stream: _service.watchInbox(),
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(
            child: Text(
              'Could not load notifications.',
              style: TextStyle(
                color: goldMode ? onGold : scheme.error,
              ),
            ),
          );
        }
        final all = snap.data;
        if (all == null) {
          return Center(
            child: CircularProgressIndicator(
              color: goldMode ? onGold : null,
            ),
          );
        }
        final items = all
            .where(
              (e) => e.isUnread && !_pendingDeletedIds.contains(e.id),
            )
            .toList();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          widget.onUnreadCount?.call(items.length);
        });

        if (items.isEmpty) {
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: goldMode
                ? const EdgeInsets.fromLTRB(20, 16, 20, 16)
                : pad,
            children: [
              if (goldMode)
                Text(
                  'You are all caught up.',
                  style: TextStyle(
                    color: onGold.withValues(alpha: 0.92),
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                )
              else
                AppSectionIntro(
                  title: 'Inbox',
                  hideAfterFirstOpen: false,
                  child: Text(
                    'You are all caught up. Journey, Workspace, dossier, and trust '
                    'updates will appear here.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
            ],
          );
        }

        if (goldMode) {
          return RefreshIndicator(
            color: onGold,
            backgroundColor: GudGideColors.primary,
            onRefresh: _onRefresh,
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              itemCount: items.length,
              separatorBuilder: (_, _) => Divider(
                height: 1,
                thickness: 1,
                color: onGold.withValues(alpha: 0.22),
              ),
              itemBuilder: (context, i) {
                return NotificationInboxTile(
                  item: items[i],
                  goldSheet: true,
                  onTap: () => _onTap(items[i]),
                  onConfirmSwipe: (direction) async {
                    final item = items[i];
                    if (direction == DismissDirection.startToEnd) {
                      return _onSwipeOpen(item);
                    }
                    return _onSwipeDelete(item);
                  },
                );
              },
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: _onRefresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: pad,
            children: [
              AppSectionCard(
                title: 'Inbox',
                trailing: markAll,
                child: Column(
                  children: [
                    for (var i = 0; i < items.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      NotificationInboxTile(
                        item: items[i],
                        onTap: () => _onTap(items[i]),
                        onConfirmSwipe: (direction) async {
                          final item = items[i];
                          if (direction == DismissDirection.startToEnd) {
                            return _onSwipeOpen(item);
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
                'Swipe right to open · swipe left to delete',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// One unread inbox row with swipe open / delete.
class NotificationInboxTile extends StatelessWidget {
  const NotificationInboxTile({
    super.key,
    required this.item,
    required this.onTap,
    required this.onConfirmSwipe,
    this.goldSheet = false,
  });

  final AppNotification item;
  final VoidCallback onTap;
  final Future<bool> Function(DismissDirection direction) onConfirmSwipe;
  final bool goldSheet;

  GudgideIcon _glyphIcon(GudgideNotificationGlyph glyph) {
    switch (glyph) {
      case GudgideNotificationGlyph.journey:
        return GudgideIcon.navJourney;
      case GudgideNotificationGlyph.workspace:
        return GudgideIcon.navWorkspace;
      case GudgideNotificationGlyph.document:
        return GudgideIcon.document;
      case GudgideNotificationGlyph.shield:
        return GudgideIcon.shield;
      case GudgideNotificationGlyph.star:
        return GudgideIcon.star;
      case GudgideNotificationGlyph.guide:
        return GudgideIcon.aiSparkle;
      case GudgideNotificationGlyph.news:
        return GudgideIcon.info;
      case GudgideNotificationGlyph.premium:
        return GudgideIcon.premium;
      case GudgideNotificationGlyph.system:
        return GudgideIcon.notifications;
    }
  }

  Widget? _inboxLeading({required ColorScheme scheme}) {
    // Why: person = peer photo; everything else = family/area glyph so likes,
    // Journey, news, and Guide never look like a fake chat DM.
    if (item.isPersonAlert) {
      final photo = ProfilePhotoAvatar.httpUrl(item.actorPhotoUrl ?? '') ?? '';
      return ProfilePhotoAvatar(photoUrl: photo, radius: goldSheet ? 22 : 20);
    }
    final icon = _glyphIcon(item.leadingGlyph);
    final bg = goldSheet
        ? GudGideColors.primaryBackground.withValues(alpha: 0.18)
        : scheme.primaryContainer;
    final fg = goldSheet
        ? GudGideColors.primaryBackground
        : scheme.onPrimaryContainer;
    return CircleAvatar(
      backgroundColor: bg,
      radius: goldSheet ? 22 : 20,
      child: AppIcon(icon, size: goldSheet ? 22 : 20, color: fg),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final when = item.createdAt;
    final timeLabel = when == null
        ? ''
        : MaterialLocalizations.of(context).formatShortDate(when.toLocal());
    final onGold = GudGideColors.primaryBackground;

    return Dismissible(
      key: ValueKey(item.id),
      background: _SwipeBanner(
        alignment: Alignment.centerLeft,
        color: goldSheet
            ? onGold.withValues(alpha: 0.22)
            : scheme.primaryContainer,
        foreground: goldSheet ? onGold : scheme.onPrimaryContainer,
        icon: GudgideIcon.email,
        label: 'Open',
      ),
      secondaryBackground: _SwipeBanner(
        alignment: Alignment.centerRight,
        color: goldSheet
            ? GudGideColors.error.withValues(alpha: 0.85)
            : scheme.errorContainer,
        foreground: goldSheet ? onGold : scheme.onErrorContainer,
        icon: GudgideIcon.delete,
        label: 'Delete',
      ),
      confirmDismiss: onConfirmSwipe,
      child: Material(
        color: Colors.transparent,
        child: ListTile(
          contentPadding: EdgeInsets.symmetric(
            horizontal: goldSheet ? 20 : 8,
            vertical: goldSheet ? 10 : 4,
          ),
          leading: _inboxLeading(scheme: scheme),
          title: Text(
            item.title,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: goldSheet ? onGold : null,
              fontSize: goldSheet ? 16 : null,
            ),
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 2),
              Text(
                item.body,
                style: TextStyle(
                  color: goldSheet ? onGold.withValues(alpha: 0.9) : null,
                ),
              ),
              if (timeLabel.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  timeLabel,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: goldSheet
                            ? onGold.withValues(alpha: 0.7)
                            : scheme.onSurfaceVariant,
                      ),
                ),
              ],
            ],
          ),
          trailing: goldSheet
              ? null
              : AppIcon(GudgideIcon.circle, size: 10, color: scheme.error),
          onTap: onTap,
        ),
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
