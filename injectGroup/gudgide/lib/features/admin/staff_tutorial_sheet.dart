import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/staff_knowledge_catalog.dart';
import 'package:gudgide/features/admin/admin_focus.dart';
import 'package:gudgide/services/staff_training_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// Modal sheet to read a staff tutorial and mark progress.
Future<void> showStaffTutorialSheet(
  BuildContext context, {
  required StaffTutorial tutorial,
  required String uid,
  String? sessionId,
  StaffTrainingService? service,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: false,
    builder: (ctx) => _StaffTutorialSheet(
      tutorial: tutorial,
      uid: uid,
      sessionId: sessionId,
      service: service ?? StaffTrainingService(),
    ),
  );
}

class _StaffTutorialSheet extends StatefulWidget {
  const _StaffTutorialSheet({
    required this.tutorial,
    required this.uid,
    required this.service,
    this.sessionId,
  });

  final StaffTutorial tutorial;
  final String uid;
  final String? sessionId;
  final StaffTrainingService service;

  @override
  State<_StaffTutorialSheet> createState() => _StaffTutorialSheetState();
}

class _StaffTutorialSheetState extends State<_StaffTutorialSheet>
    with WidgetsBindingObserver {
  bool _busy = false;
  bool _marked = false;
  late DateTime _openedAt;
  Timer? _tick;
  int _activeSeconds = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _openedAt = DateTime.now();
    widget.service
        .markTutorialOpened(
          uid: widget.uid,
          tutorialId: widget.tutorial.id,
          sessionId: widget.sessionId,
        )
        .catchError((_) {});
    // Why: 5s ticks keep dwell honest without writing Firestore every second.
    _tick = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted) return;
      setState(() {
        _activeSeconds = DateTime.now().difference(_openedAt).inSeconds;
      });
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    final seconds = DateTime.now().difference(_openedAt).inSeconds;
    if (seconds > 0) {
      unawaited(
        widget.service.recordTutorialDwell(
          uid: widget.uid,
          tutorialId: widget.tutorial.id,
          activeSeconds: seconds,
          sessionId: widget.sessionId,
        ),
      );
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      final seconds = DateTime.now().difference(_openedAt).inSeconds;
      unawaited(
        widget.service.recordTutorialDwell(
          uid: widget.uid,
          tutorialId: widget.tutorial.id,
          activeSeconds: seconds,
          sessionId: widget.sessionId,
        ),
      );
    }
  }

  Future<void> _complete() async {
    if (_busy) return;
    setState(() => _busy = true);
    final seconds = DateTime.now().difference(_openedAt).inSeconds;
    try {
      await widget.service.markTutorialCompleted(
        uid: widget.uid,
        tutorialId: widget.tutorial.id,
        sessionId: widget.sessionId,
        activeSeconds: seconds,
      );
      if (mounted) {
        setState(() {
          _marked = true;
          _busy = false;
          _activeSeconds = seconds;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        TopNoticeMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save progress: $e')),
        );
      }
    }
  }

  void _openModule() {
    final link = widget.tutorial.adminDeepLink;
    if (link == null) return;
    Navigator.of(context).pop();
    AdminFocus.requestDeepLink(link);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = widget.tutorial;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final dwell = _activeSeconds > 0
        ? _activeSeconds
        : DateTime.now().difference(_openedAt).inSeconds;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + bottom),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(t.title, style: theme.textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                '${t.category.label} · ~${t.estimatedMinutes} min · '
                '${dwell}s on this page',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              AppSectionCard(
                title: 'Summary',
                child: Text(t.summary),
              ),
              AppSectionCard(
                title: 'How to use it',
                child: Text(t.body),
              ),
              if (t.adminDeepLink != null) ...[
                FilledButton.tonal(
                  onPressed: _openModule,
                  child: const Text('Open in Admin'),
                ),
                const SizedBox(height: 8),
              ],
              FilledButton(
                onPressed: _busy || _marked ? null : _complete,
                child: Text(
                  _marked
                      ? 'Marked as read'
                      : _busy
                          ? 'Saving…'
                          : 'Mark as read',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
