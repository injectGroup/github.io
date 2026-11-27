import 'package:flutter/material.dart';
import 'package:gudgide/core/theme.dart';

/// Whether the shell gold strip should paint for this unread count.
///
/// Why: keep visibility as a pure rule so widget tests do not need a full shell.
bool shouldShowInboxUnreadStrip(int unreadCount) => unreadCount > 0;

/// Thin gold line + unread counter at the top of the signed-in shell.
///
/// Tap (primary) opens the in-app inbox. A short downward drag also opens —
/// enhancement only; the strip stays a clear tappable target for a11y.
/// Renders nothing when [unreadCount] is zero.
class InboxUnreadStrip extends StatefulWidget {
  const InboxUnreadStrip({
    super.key,
    required this.unreadCount,
    required this.onOpen,
  });

  final int unreadCount;
  final VoidCallback onOpen;

  static const double height = 28;
  static const double _lineThickness = 1.5;
  static const double _pullOpenDistance = 36;
  static const double _pullOpenVelocity = 280;

  @override
  State<InboxUnreadStrip> createState() => _InboxUnreadStripState();
}

class _InboxUnreadStripState extends State<InboxUnreadStrip> {
  double _dragDy = 0;
  bool _openedThisDrag = false;

  void _open() {
    if (_openedThisDrag) return;
    _openedThisDrag = true;
    widget.onOpen();
  }

  @override
  Widget build(BuildContext context) {
    if (!shouldShowInboxUnreadStrip(widget.unreadCount)) {
      return const SizedBox.shrink();
    }

    final unreadCount = widget.unreadCount;
    final label = unreadCount > 99 ? '99+' : '$unreadCount';
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final gold = Theme.of(context).brightness == Brightness.dark
        ? GudGideColors.goldBright
        : GudGideColors.primary;

    final body = Semantics(
      button: true,
      label: unreadCount == 1
          ? '1 unread notification'
          : '$unreadCount unread notifications',
      hint: 'Opens notification inbox',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onOpen,
          child: SizedBox(
            height: InboxUnreadStrip.height,
            width: double.infinity,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Expanded(
                    child: _GoldLine(
                      color: gold,
                      thickness: InboxUnreadStrip._lineThickness,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(
                      label,
                      style: TextStyle(
                        color: gold,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        height: 1,
                        letterSpacing: 0.2,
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

    // Why: optional pull-down opens the same inbox; tap remains the main path.
    final interactive = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragStart: (_) {
        _dragDy = 0;
        _openedThisDrag = false;
      },
      onVerticalDragUpdate: (details) {
        _dragDy += details.delta.dy;
        if (_dragDy >= InboxUnreadStrip._pullOpenDistance) {
          _open();
        }
      },
      onVerticalDragEnd: (details) {
        final dy = details.primaryVelocity ?? 0;
        if (!_openedThisDrag &&
            dy > InboxUnreadStrip._pullOpenVelocity) {
          widget.onOpen();
        }
        _dragDy = 0;
        _openedThisDrag = false;
      },
      onVerticalDragCancel: () {
        _dragDy = 0;
        _openedThisDrag = false;
      },
      child: body,
    );

    if (reduceMotion) return interactive;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) {
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, (1 - t) * -6),
            child: child,
          ),
        );
      },
      child: interactive,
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
      color: color.withValues(alpha: 0.85),
      child: SizedBox(height: thickness, width: double.infinity),
    );
  }
}
