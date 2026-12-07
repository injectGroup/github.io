import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/notification_sounds.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/notifications/notification_open.dart';
import 'package:gudgide/features/notifications/reminder_alarm_controller.dart';
import 'package:gudgide/services/native_reminder_alarm.dart';
import 'package:gudgide/widgets/app_icon.dart';

/// Full-screen Workspace reminder alarm; rings until the member swipes open.
class ReminderAlarmScreen extends StatefulWidget {
  const ReminderAlarmScreen({
    super.key,
    required this.target,
    required this.tone,
    required this.vibrationEnabled,
    required this.onOpened,
    this.controller,
  });

  final NotificationOpenTarget target;
  final GudgideNotificationSound tone;
  final bool vibrationEnabled;
  final Future<void> Function() onOpened;

  /// Injected in tests; production creates its own controller.
  final ReminderAlarmController? controller;

  @override
  State<ReminderAlarmScreen> createState() => _ReminderAlarmScreenState();
}

class _ReminderAlarmScreenState extends State<ReminderAlarmScreen> {
  ReminderAlarmController? _owned;
  late final ReminderAlarmController _controller;
  double _dragExtent = 0;
  bool _opening = false;

  static const _swipeThreshold = 120.0;

  @override
  void initState() {
    super.initState();
    final injected = widget.controller;
    if (injected != null) {
      _controller = injected;
    } else {
      _owned = ReminderAlarmController();
      _controller = _owned!;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      // Why: start Flutter tone first, then dismiss Island / native Beacon loop
      // — stopping earlier left a silent gap; Open path stays stash→screen.
      await _controller.start(
        tone: widget.tone,
        vibrationEnabled: widget.vibrationEnabled,
      );
      if (!mounted) return;
      await NativeReminderAlarm.instance.stopActive();
    });
  }

  @override
  void dispose() {
    if (_owned != null) {
      unawaited(_owned!.dispose());
    } else {
      unawaited(_controller.stop());
    }
    super.dispose();
  }

  Future<void> _completeOpen() async {
    if (_opening) return;
    _opening = true;
    await _controller.stop();
    if (!mounted) return;
    await widget.onOpened();
  }

  void _onHorizontalDragUpdate(DragUpdateDetails details) {
    if (_opening) return;
    setState(() {
      _dragExtent = (_dragExtent + details.delta.dx).clamp(0.0, 220.0);
    });
  }

  void _onHorizontalDragEnd(DragEndDetails details) {
    if (_opening) return;
    final fling = details.primaryVelocity ?? 0;
    if (_dragExtent >= _swipeThreshold || fling > 800) {
      unawaited(_completeOpen());
      return;
    }
    setState(() => _dragExtent = 0);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final title = (widget.target.title?.trim().isNotEmpty ?? false)
        ? widget.target.title!.trim()
        : 'gudgide reminder';
    final body = (widget.target.body?.trim().isNotEmpty ?? false)
        ? widget.target.body!.trim()
        : 'Swipe right to open';
    // Why: web / reduced-motion / tests lack a reliable swipe — offer tap too.
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final preferTap = kIsWeb || reduceMotion;
    final actionLabel = preferTap ? 'Tap to open' : 'Swipe to open';

    return Material(
      color: GudGideColors.secondaryBackground,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
          child: Column(
            children: [
              const Spacer(),
              AppIcon(
                GudgideIcon.alarm,
                size: 72,
                color: GudGideColors.goldBright,
              ),
              const SizedBox(height: 28),
              Text(
                title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: GudGideColors.cream,
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 12),
              Text(
                body,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: GudGideColors.cream.withValues(alpha: 0.85),
                    ),
              ),
              const Spacer(),
              Semantics(
                label: 'Open reminder',
                button: true,
                onTap: () => unawaited(_completeOpen()),
                child: GestureDetector(
                  onHorizontalDragUpdate: _onHorizontalDragUpdate,
                  onHorizontalDragEnd: _onHorizontalDragEnd,
                  // Why: accessible alternative when swipe is unavailable.
                  onTap: () => unawaited(_completeOpen()),
                  child: Container(
                    height: 64,
                    decoration: BoxDecoration(
                      color: scheme.surface.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(32),
                      border: Border.all(
                        color: GudGideColors.goldBright.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Stack(
                      alignment: Alignment.centerLeft,
                      children: [
                        Center(
                          child: Text(
                            actionLabel,
                            style: const TextStyle(
                              color: GudGideColors.cream,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ),
                        Transform.translate(
                          offset: Offset(_dragExtent, 0),
                          child: Container(
                            width: 56,
                            height: 56,
                            margin: const EdgeInsets.only(left: 4),
                            decoration: const BoxDecoration(
                              color: GudGideColors.goldBright,
                              shape: BoxShape.circle,
                            ),
                            child: AppIcon(
                              GudgideIcon.alarm,
                              size: 22,
                              color: GudGideColors.secondaryBackground,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                preferTap
                    ? 'Opens your reminder destination'
                    : 'Keep sliding until it opens',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: GudGideColors.cream.withValues(alpha: 0.65),
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
