import 'package:flutter/material.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/notifications/notifications_inbox_body.dart';
import 'package:gudgide/services/notification_service.dart';

/// Whether the shell gold strip should paint for this unread count.
///
/// Why: keep visibility as a pure rule so widget tests do not need a full shell.
bool shouldShowInboxUnreadStrip(int unreadCount) => unreadCount > 0;

/// Gold handle + pull-down notification center at the top of the signed-in shell.
///
/// Collapsed: a wide counter pill on a gold line (wide enough for `99+`).
/// Expanded: the handle stays put and a panel grows downward with the unread
/// inbox (swipe right = read, swipe left = delete). Tap expands; drag down
/// expands; drag up collapses. Renders nothing when [unreadCount] is zero.
class InboxUnreadStrip extends StatefulWidget {
  const InboxUnreadStrip({
    super.key,
    required this.unreadCount,
    this.service,
  });

  final int unreadCount;
  final NotificationInboxClient? service;

  /// Collapsed handle height (must fit the counter pill comfortably).
  static const double handleHeight = 36;

  /// Minimum width of the unread counter pill (fits `99+`).
  static const double counterMinWidth = 48;

  static const double _lineThickness = 2;
  static const double _expandOpenDistance = 40;
  static const double _collapseDistance = 40;
  static const double _panelFraction = 0.46;
  static const double _panelMin = 220;
  static const double _panelMax = 420;

  @override
  State<InboxUnreadStrip> createState() => _InboxUnreadStripState();
}

class _InboxUnreadStripState extends State<InboxUnreadStrip>
    with SingleTickerProviderStateMixin {
  late final AnimationController _expand;
  double _dragDy = 0;
  bool _dragging = false;

  bool get _isExpanded => _expand.value > 0.92;

  @override
  void initState() {
    super.initState();
    _expand = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
  }

  @override
  void didUpdateWidget(covariant InboxUnreadStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Why: when the last unread clears, collapse so the strip can disappear.
    if (widget.unreadCount <= 0 && _expand.value > 0) {
      _expand.value = 0;
    }
  }

  @override
  void dispose() {
    _expand.dispose();
    super.dispose();
  }

  void _toggle() {
    if (_isExpanded) {
      _collapse();
    } else {
      _open();
    }
  }

  void _open() {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      _expand.value = 1;
    } else {
      _expand.forward();
    }
  }

  void _collapse() {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      _expand.value = 0;
    } else {
      _expand.reverse();
    }
  }

  double _panelHeight(BuildContext context) {
    final h = MediaQuery.sizeOf(context).height * InboxUnreadStrip._panelFraction;
    return h.clamp(InboxUnreadStrip._panelMin, InboxUnreadStrip._panelMax);
  }

  @override
  Widget build(BuildContext context) {
    if (!shouldShowInboxUnreadStrip(widget.unreadCount)) {
      return const SizedBox.shrink();
    }

    final unreadCount = widget.unreadCount;
    final label = unreadCount > 99 ? '99+' : '$unreadCount';
    final gold = Theme.of(context).brightness == Brightness.dark
        ? GudGideColors.goldBright
        : GudGideColors.primary;
    final scheme = Theme.of(context).colorScheme;
    final panelH = _panelHeight(context);

    final handle = Semantics(
      button: true,
      expanded: _isExpanded,
      label: unreadCount == 1
          ? '1 unread notification'
          : '$unreadCount unread notifications',
      hint: _isExpanded
          ? 'Collapse notification center'
          : 'Expand notification center',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _toggle,
          child: SizedBox(
            height: InboxUnreadStrip.handleHeight,
            width: double.infinity,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: _GoldLine(
                      color: gold,
                      thickness: InboxUnreadStrip._lineThickness,
                    ),
                  ),
                  // Why: a wide pill so the counter never looks clipped or
                  // squeezed between hairline rules.
                  Container(
                    constraints: const BoxConstraints(
                      minWidth: InboxUnreadStrip.counterMinWidth,
                      minHeight: 28,
                    ),
                    margin: const EdgeInsets.symmetric(horizontal: 10),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: gold.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: gold, width: 1.5),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      label,
                      style: TextStyle(
                        color: gold,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        height: 1,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                  Expanded(
                    child: _GoldLine(
                      color: gold,
                      thickness: InboxUnreadStrip._lineThickness,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    final interactiveHandle = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragStart: (_) {
        _dragging = true;
        _dragDy = 0;
      },
      onVerticalDragUpdate: (details) {
        if (!_dragging) return;
        _dragDy += details.delta.dy;
        if (!_isExpanded && _dragDy > 0) {
          // Pull down from collapsed → grow panel with the finger.
          final t =
              (_dragDy / InboxUnreadStrip._expandOpenDistance).clamp(0.0, 1.0);
          _expand.value = t;
        } else if (_expand.value > 0 && _dragDy < 0) {
          // Pull up while open → shrink.
          final up = -_dragDy;
          final t =
              (1 - (up / InboxUnreadStrip._collapseDistance)).clamp(0.0, 1.0);
          _expand.value = t;
        }
      },
      onVerticalDragEnd: (details) {
        _dragging = false;
        final v = details.primaryVelocity ?? 0;
        if (_expand.value >= 0.45 || v > 420) {
          _open();
        } else if (_expand.value < 0.45 || v < -420) {
          _collapse();
        } else if (_dragDy >= InboxUnreadStrip._expandOpenDistance) {
          _open();
        } else {
          _collapse();
        }
        _dragDy = 0;
      },
      onVerticalDragCancel: () {
        _dragging = false;
        _dragDy = 0;
        if (_expand.value >= 0.45) {
          _open();
        } else {
          _collapse();
        }
      },
      child: handle,
    );

    return AnimatedBuilder(
      animation: _expand,
      builder: (context, _) {
        final t = Curves.easeOutCubic.transform(_expand.value);
        final height = panelH * t;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            interactiveHandle,
            ClipRect(
              child: SizedBox(
                height: height,
                child: height < 1
                    ? const SizedBox.shrink()
                    : Material(
                        color: scheme.surface,
                        elevation: 2,
                        shadowColor: Colors.black26,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            border: Border(
                              bottom: BorderSide(
                                color: gold.withValues(alpha: 0.45),
                              ),
                            ),
                          ),
                          child: Opacity(
                            opacity: t.clamp(0.0, 1.0),
                            child: NotificationsInboxBody(
                              service: widget.service,
                              compact: true,
                              onItemOpened: _collapse,
                            ),
                          ),
                        ),
                      ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _GoldLine extends StatelessWidget {
  const _GoldLine({required this.color, required this.thickness});

  final Color color;
  final double thickness;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: color.withValues(alpha: 0.9),
      child: SizedBox(height: thickness, width: double.infinity),
    );
  }
}
