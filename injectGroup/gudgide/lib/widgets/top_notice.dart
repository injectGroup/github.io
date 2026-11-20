import 'dart:async';

import 'package:flutter/material.dart';

/// One notice waiting to be shown at the top of the screen.
@immutable
class TopNoticeEntry {
  const TopNoticeEntry({
    required this.id,
    required this.content,
    required this.duration,
    this.action,
    this.backgroundColor,
  });

  final int id;
  final Widget content;
  final Duration duration;
  final SnackBarAction? action;
  final Color? backgroundColor;
}

/// App-wide success / error / info notices that drop down from the top.
///
/// Why: Material snack bars slide up from the bottom, where the floating
/// liquid-glass nav bar covers them, so members never saw confirmations or
/// errors. This is a drop-in for `ScaffoldMessenger` — call sites keep passing
/// a [SnackBar] so copy, duration and action stay declared where they were.
///
/// One notice at a time: a new one replaces the current one, which keeps a
/// burst of taps (for example reactions) from queuing stale messages.
class TopNoticeMessenger extends ChangeNotifier {
  TopNoticeMessenger._();

  static final TopNoticeMessenger instance = TopNoticeMessenger._();

  /// Mirrors Flutter's `ScaffoldMessenger.of(context)`. The messenger is app-wide, so
  /// [context] is not needed and it stays valid after a route is popped.
  static TopNoticeMessenger of(BuildContext context) => instance;

  TopNoticeEntry? _current;
  int _seq = 0;

  TopNoticeEntry? get current => _current;

  void showSnackBar(SnackBar snackBar) {
    _current = TopNoticeEntry(
      id: ++_seq,
      content: snackBar.content,
      duration: snackBar.duration,
      action: snackBar.action,
      backgroundColor: snackBar.backgroundColor,
    );
    notifyListeners();
  }

  void hideCurrent() {
    if (_current == null) return;
    _current = null;
    notifyListeners();
  }
}

/// Fling speed (logical px/s, negative = upward) that counts as a dismiss swipe.
const _swipeUpVelocity = -200.0;

/// Mounts the top notice layer above the whole app (routes, sheets, nav bar).
class TopNoticeHost extends StatelessWidget {
  const TopNoticeHost({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        const Positioned(top: 0, left: 0, right: 0, child: _TopNoticeLayer()),
      ],
    );
  }
}

class _TopNoticeLayer extends StatefulWidget {
  const _TopNoticeLayer();

  @override
  State<_TopNoticeLayer> createState() => _TopNoticeLayerState();
}

class _TopNoticeLayerState extends State<_TopNoticeLayer>
    with SingleTickerProviderStateMixin {
  static const _enterDuration = Duration(milliseconds: 260);
  static const _exitDuration = Duration(milliseconds: 180);

  final _messenger = TopNoticeMessenger.instance;
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _enterDuration,
    reverseDuration: _exitDuration,
  );
  late final Animation<Offset> _slide =
      Tween<Offset>(begin: const Offset(0, -1.2), end: Offset.zero).animate(
        CurvedAnimation(
          parent: _controller,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        ),
      );

  Timer? _timer;
  // Kept after dismissal so the exit animation still has content to show.
  TopNoticeEntry? _shown;

  @override
  void initState() {
    super.initState();
    _messenger.addListener(_onMessengerChanged);
  }

  @override
  void dispose() {
    _messenger.removeListener(_onMessengerChanged);
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onMessengerChanged() {
    _timer?.cancel();
    final next = _messenger.current;
    if (next == null) {
      _controller.reverse();
      return;
    }
    setState(() => _shown = next);
    _controller.forward(from: 0);
    _timer = Timer(next.duration, () {
      if (_messenger.current?.id == next.id) _messenger.hideCurrent();
    });
  }

  @override
  Widget build(BuildContext context) {
    final entry = _shown;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    _controller
      ..duration = reduceMotion ? Duration.zero : _enterDuration
      ..reverseDuration = reduceMotion ? Duration.zero : _exitDuration;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        if (entry == null || _controller.isDismissed) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            MediaQuery.paddingOf(context).top + 8,
            16,
            0,
          ),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: SlideTransition(
                position: _slide,
                child: FadeTransition(
                  opacity: _controller,
                  child: _NoticeCard(
                    entry: entry,
                    onDismiss: _messenger.hideCurrent,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({required this.entry, required this.onDismiss});

  final TopNoticeEntry entry;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final snackTheme = theme.snackBarTheme;
    final background =
        entry.backgroundColor ??
        snackTheme.backgroundColor ??
        theme.colorScheme.inverseSurface;
    final textStyle =
        snackTheme.contentTextStyle ??
        theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onInverseSurface,
        );
    final action = entry.action;

    return Semantics(
      container: true,
      liveRegion: true,
      child: GestureDetector(
        onTap: onDismiss,
        // Why: swiping up mirrors how the notice arrived.
        onVerticalDragEnd: (details) {
          final swipedUp = (details.primaryVelocity ?? 0) < _swipeUpVelocity;
          if (swipedUp) onDismiss();
        },
        child: Material(
          color: background,
          elevation: 6,
          shape:
              snackTheme.shape ??
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: DefaultTextStyle(
                    style: textStyle ?? const TextStyle(),
                    child: entry.content,
                  ),
                ),
                if (action != null) ...[
                  const SizedBox(width: 12),
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor:
                          action.textColor ?? snackTheme.actionTextColor,
                    ),
                    onPressed: () {
                      onDismiss();
                      action.onPressed();
                    },
                    child: Text(action.label),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
