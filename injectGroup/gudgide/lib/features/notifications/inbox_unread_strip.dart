import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/notifications/notifications_inbox_body.dart';
import 'package:gudgide/services/notification_service.dart';

/// Whether the shell gold strip should paint for this unread count.
bool shouldShowInboxUnreadStrip(int unreadCount) => unreadCount > 0;

/// Approx row height used to grow the sheet with notification count.
const double kInboxGoldRowExtent = 96;

/// Header + bottom thumb chrome height (excluding safe insets).
const double kInboxGoldChromeExtent = 96;

/// Solid gold top handle. Tap / pull-down opens a full-width gold dropdown
/// overlay over the shell — pages never move. Hidden when unread is zero.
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
        initialUnreadHint: widget.unreadCount,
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
    final onGold = GudGideColors.primaryBackground;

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

/// Full-width solid-gold notification dropdown over the shell.
Future<void> showInboxNotificationDropdown({
  required BuildContext context,
  required Color gold,
  NotificationInboxClient? service,
  int initialUnreadHint = 1,
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black.withValues(alpha: 0.45),
    transitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (ctx, animation, secondaryAnimation) {
      return _InboxGoldDropdownSheet(
        gold: gold,
        service: service,
        initialUnreadHint: initialUnreadHint,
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
          begin: const Offset(0, -0.06),
          end: Offset.zero,
        ).animate(curved),
        child: FadeTransition(opacity: curved, child: child),
      );
    },
  );
}

class _InboxGoldDropdownSheet extends StatefulWidget {
  const _InboxGoldDropdownSheet({
    required this.gold,
    required this.initialUnreadHint,
    this.service,
  });

  final Color gold;
  final int initialUnreadHint;
  final NotificationInboxClient? service;

  @override
  State<_InboxGoldDropdownSheet> createState() =>
      _InboxGoldDropdownSheetState();
}

class _InboxGoldDropdownSheetState extends State<_InboxGoldDropdownSheet> {
  static const _bottomRadius = 28.0;
  static const _thumbHeight = 44.0;

  late double _height;
  int _unread = 0;
  Future<void> Function()? _markAll;
  bool _marking = false;
  double _dragAccum = 0;

  bool _sizedOnce = false;

  @override
  void initState() {
    super.initState();
    _unread = widget.initialUnreadHint.clamp(1, 99);
    _height = 320;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_sizedOnce) {
      _sizedOnce = true;
      _height = _heightForCount(_unread);
    }
  }

  double get _maxHeight {
    final size = MediaQuery.sizeOf(context);
    // Why: can go edge-to-edge full screen when the inbox is long.
    return size.height;
  }

  double get _minHeight {
    final top = MediaQuery.paddingOf(context).top;
    return top + kInboxGoldChromeExtent + kInboxGoldRowExtent;
  }

  double _heightForCount(int count) {
    final top = MediaQuery.paddingOf(context).top;
    final raw = top +
        kInboxGoldChromeExtent +
        math.max(1, count) * kInboxGoldRowExtent;
    return raw.clamp(_minHeight, _maxHeight);
  }

  void _onUnreadCount(int count) {
    if (!mounted) return;
    final next = _heightForCount(count);
    double? heightUpdate;
    // Grow/shrink with count unless the member already dragged taller.
    if (count == 0) {
      heightUpdate = next;
    } else if (_height < next) {
      heightUpdate = next;
    } else if ((_height - next).abs() > 8 && _height < _maxHeight - 4) {
      // Only auto-shrink when not near full-screen drag.
      if (_height < _maxHeight - 24) heightUpdate = next;
    }

    final unreadChanged = count != _unread;
    final heightChanged =
        heightUpdate != null && (heightUpdate - _height).abs() > 0.5;
    if (!unreadChanged && !heightChanged) return;

    setState(() {
      _unread = count;
      if (heightUpdate != null) _height = heightUpdate;
    });
    if (count == 0) {
      // Brief pause so "caught up" can paint, then dismiss.
      Future<void>.delayed(const Duration(milliseconds: 450), () {
        if (mounted) Navigator.of(context).maybePop();
      });
    }
  }

  void _onThumbDragUpdate(DragUpdateDetails d) {
    setState(() {
      _height = (_height + d.delta.dy).clamp(_minHeight, _maxHeight);
      _dragAccum += d.delta.dy;
    });
  }

  void _onThumbDragEnd(DragEndDetails d) {
    final v = d.primaryVelocity ?? 0;
    // Why: flick up / drag up past threshold collapses the sheet to the top.
    if (_dragAccum < -56 || v < -520) {
      Navigator.of(context).maybePop();
      return;
    }
    // Flick down → full screen.
    if (_dragAccum > 72 || v > 620) {
      setState(() => _height = _maxHeight);
    } else {
      setState(() => _height = _heightForCount(_unread));
    }
    _dragAccum = 0;
  }

  Future<void> _markAllRead() async {
    final fn = _markAll;
    if (fn == null || _marking) return;
    setState(() => _marking = true);
    try {
      await fn();
    } finally {
      if (mounted) setState(() => _marking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final onGold = GudGideColors.primaryBackground;
    final topInset = MediaQuery.paddingOf(context).top;

    return Align(
      alignment: Alignment.topCenter,
      child: Material(
        color: widget.gold,
        elevation: 10,
        shadowColor: Colors.black45,
        // Why: curve the bottom to the soft device-edge language; top is flush.
        borderRadius: const BorderRadius.vertical(
          bottom: Radius.circular(_bottomRadius),
        ),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          width: double.infinity,
          height: _height,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(height: topInset),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 8, 6),
                child: Row(
                  children: [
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
                    TextButton(
                      onPressed: _marking ? null : _markAllRead,
                      child: _marking
                          ? SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: onGold,
                              ),
                            )
                          : Text(
                              'Mark as read',
                              style: TextStyle(
                                color: onGold,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: NotificationsInboxBody(
                  service: widget.service,
                  compact: true,
                  goldSheet: true,
                  onUnreadCount: _onUnreadCount,
                  exposeMarkAll: (fn) => _markAll = fn,
                  onItemOpened: () => Navigator.of(context).maybePop(),
                ),
              ),
              // Why: thumb zone at the bottom — drag up to collapse, down to
              // open fuller / full screen. Not a top hairline.
              Builder(
                builder: (context) {
                  // Why: home-indicator inset only when the sheet reaches the
                  // device bottom; mid-screen sheets sit above that edge.
                  final nearFull = _height >= _maxHeight - 8;
                  final bottomPad = nearFull
                      ? MediaQuery.paddingOf(context).bottom
                      : 0.0;
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onVerticalDragStart: (_) => _dragAccum = 0,
                    onVerticalDragUpdate: _onThumbDragUpdate,
                    onVerticalDragEnd: _onThumbDragEnd,
                    onVerticalDragCancel: () => _dragAccum = 0,
                    child: SizedBox(
                      height: _thumbHeight + bottomPad,
                      width: double.infinity,
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Container(
                            width: 48,
                            height: 5,
                            decoration: BoxDecoration(
                              color: onGold.withValues(alpha: 0.45),
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
