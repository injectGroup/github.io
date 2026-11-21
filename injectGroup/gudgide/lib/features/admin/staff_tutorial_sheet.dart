import 'package:flutter/material.dart';
import 'package:gudgide/core/staff_knowledge_catalog.dart';
import 'package:gudgide/features/admin/admin_focus.dart';
import 'package:gudgide/services/staff_training_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';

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
    showDragHandle: true,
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

class _StaffTutorialSheetState extends State<_StaffTutorialSheet> {
  bool _busy = false;
  bool _marked = false;

  @override
  void initState() {
    super.initState();
    widget.service
        .markTutorialOpened(
          uid: widget.uid,
          tutorialId: widget.tutorial.id,
          sessionId: widget.sessionId,
        )
        .catchError((_) {});
  }

  Future<void> _complete() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.service.markTutorialCompleted(
        uid: widget.uid,
        tutorialId: widget.tutorial.id,
        sessionId: widget.sessionId,
      );
      if (mounted) {
        setState(() {
          _marked = true;
          _busy = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(context).showSnackBar(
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
                '${t.category.label} · ~${t.estimatedMinutes} min',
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
