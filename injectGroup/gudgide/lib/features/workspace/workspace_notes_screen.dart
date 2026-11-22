import 'package:flutter/material.dart';
import 'package:gudgide/core/app_nav_scope.dart';
import 'package:gudgide/features/workspace/workspace_focus.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';
import 'package:gudgide/features/workspace/workspace_notes_section.dart';
import 'package:gudgide/services/workspace_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';

/// Notes surface — prefers Workspace Notes tab; falls back to a pushed route.
class WorkspaceNotesScreen extends StatelessWidget {
  const WorkspaceNotesScreen({
    super.key,
    required this.service,
  });

  final WorkspaceService service;

  /// Deep-link helper: switch Workspace to Notes when possible.
  static Future<void> open(
    BuildContext context, {
    required WorkspaceService service,
  }) {
    WorkspaceFocus.request(WorkspaceSection.notes);
    final nav = AppNavController.active;
    if (nav != null) {
      nav.onSelectTab(3);
      return Future<void>.value();
    }
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WorkspaceNotesScreen(service: service),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notes'),
      ),
      body: StreamBuilder<List<WorkspaceNote>>(
        stream: service.watchNotes(),
        builder: (context, snap) {
          final notes = snap.data ?? const <WorkspaceNote>[];
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              const AppSectionIntro(
                title: 'Notes',
                child: Text(
                  'Your private research space — personal details stay here. '
                  'Journey chat saves useful notes automatically; Paste or Save '
                  'anytime (topics are tagged on save). Public chat still strips '
                  'personal details.',
                ),
              ),
              const SizedBox(height: 8),
              AppSectionCard(
                title: 'Scratchpad',
                bottomPadding: 14,
                child: WorkspaceNotesSection(
                  notes: notes,
                  service: service,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
