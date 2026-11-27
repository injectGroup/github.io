import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/notifications/notifications_inbox_body.dart';
import 'package:gudgide/services/notification_service.dart';

/// Whether the shell gold strip should paint for this unread count.
bool shouldShowInboxUnreadStrip(int unreadCount) => unreadCount > 0;

/// Solid gold top handle. Tap / pull-down opens a full-width gold dropdown
/// overlay over the shell (same modal idea as Documents/Goals Add) — pages
/// never move. Hidden when [unreadCount] is zero.
class InboxUnreadStrip extends StatefulWidget {
  const InboxUnreadStrip({
    super.key,
    required this.unreadCount,
    this.service,
  });

  final int unreadCount;
  final NotificationInboxClient? service;

  /// Bar taller than the counter so the digit sits inside solid gold chrome.
  static const double handleHeight = 52;

  static const double counterMinWidth = 52;
  static const double _pullOpenDistance = 28;
  static const double _pullOpenVelocity = 380;

  @override
  State<InboxUnreadStrip> createState() => _InboxUnreadStripState();
}

class _InboxUnreadStripState extends State<InboxUnreadStrip> {
  double _dragDy = 0;
  bool _opening = false;

  Color get _gold {
    final bright = Theme.of(context).brightness == Brightness.dark;
    return bright ? GudGideColors.goldBright : GudGideColors.primary;
  }

  Future<void> _openDropdown() async {
    if (_opening || !mounted) return;
    _opening = true;
    try {
      await showInboxNotificationDropdown(
        context: context,
        service: widget.service,
        gold: _gold,
      );
    } finally {
      _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!shouldShowInboxUnreadStrip(widget.unreadCount)) {
      return const SizedBox.shrink();
    }

    final unreadCount = widget.unreadCount;
    final label = unreadCount > 99 ? '99+' : '$unreadCount';
    final gold = _gold;
    // Why: cream/dark ink on solid gold — not gold-on-gold outlines.
    final onGold = Theme.of(context).brightness == Brightness.dark
        ? GudGideColors.primaryBackground
        : GudGideColors.primaryBackground;

    return Semantics(
      button: true,
      label: unreadCount == 1
          ? '1 unread notification'
          : '$unreadCount unread notifications',
      hint: 'Opens notification dropdown',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onVerticalDragStart: (_) => _dragDy = 0,
        onVerticalDragUpdate: (d) => _dragDy += d.delta.dy,
        onVerticalDragEnd: (d) {
          final v = d.primaryVelocity ?? 0;
          if (_dragDy >= InboxUnreadStrip._pullOpenDistance ||
              v > InboxUnreadStrip._pullOpenVelocity) {
            unawaited(_openDropdown());
          }
          _dragDy = 0;
        },
        onVerticalDragCancel: () => _dragDy = 0,
        child: Material(
          color: gold,
          child: InkWell(
            onTap: () => unawaited(_openDropdown()),
            splashColor: onGold.withValues(alpha: 0.12),
            highlightColor: onGold.withValues(alpha: 0.08),
            child: SizedBox(
              height: InboxUnreadStrip.handleHeight,
              width: double.infinity,
              child: Center(
                child: Container(
                  constraints: const BoxConstraints(
                    minWidth: InboxUnreadStrip.counterMinWidth,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: onGold.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    label,
                    style: TextStyle(
                      color: onGold,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      height: 1,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Full-width gold notification dropdown over the entire shell.
///
/// Why: Documents/Goals Add use modal sheets so pages stay put; this is the
/// same idea from the top — barrier dismiss, no Column reflow.
Future<void> showInboxNotificationDropdown({
  required BuildContext context,
  required Color gold,
  NotificationInboxClient? service,
}) {
  final size = MediaQuery.sizeOf(context);
  final topInset = MediaQuery.paddingOf(context).top;
  final panelHeight =
      (size.height * 0.55).clamp(280.0, size.height - topInset - 48);

  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black.withValues(alpha: 0.45),
    transitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (ctx, animation, secondaryAnimation) {
      final onGold = GudGideColors.primaryBackground;
      return SafeArea(
        bottom: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: Material(
            color: gold,
            elevation: 8,
            shadowColor: Colors.black38,
            child: SizedBox(
              width: double.infinity,
              height: panelHeight,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Why: drag handle + title row mirrors Workspace tall sheets.
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 8, 4, 4),
                    child: Row(
                      children: [
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Notifications',
                            style: TextStyle(
                              color: onGold,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Close',
                          onPressed: () => Navigator.of(ctx).maybePop(),
                          icon: Icon(Icons.close, color: onGold),
                        ),
                      ],
                    ),
                  ),
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: onGold.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: Theme(
                      // Why: list cards stay readable on the gold chrome.
                      data: Theme.of(ctx).copyWith(
                        colorScheme: Theme.of(ctx).colorScheme.copyWith(
                              surface: onGold,
                              surfaceContainerLowest: onGold,
                            ),
                      ),
                      child: NotificationsInboxBody(
                        service: service,
                        compact: true,
                        onItemOpened: () => Navigator.of(ctx).maybePop(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
    transitionBuilder: (ctx, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, -0.08),
          end: Offset.zero,
        ).animate(curved),
        child: FadeTransition(
          opacity: curved,
          child: child,
        ),
      );
    },
  );
}
