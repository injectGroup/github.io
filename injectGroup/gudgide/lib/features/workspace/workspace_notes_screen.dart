import 'package:flutter/material.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';
import 'package:gudgide/features/workspace/workspace_notes_section.dart';
import 'package:gudgide/services/workspace_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';

/// Dedicated notes surface opened from the Workspace calendar notes icon.
class WorkspaceNotesScreen extends StatelessWidget {
  const WorkspaceNotesScreen({
    super.key,
    required this.service,
  });

  final WorkspaceService service;

  static Future<void> open(
    BuildContext context, {
    required WorkspaceService service,
  }) {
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
              AppSectionCard(
                title: 'Research scratchpad',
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
