import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:gudgide/features/workspace/workspace_document_refine_screen.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// A destination face/page/checklist slot a scan can fill.
class WorkspaceScanTargetSlot {
  const WorkspaceScanTargetSlot({
    required this.id,
    required this.label,
    this.pageIndex,
    this.checklistItemId,
  });

  final String id;
  final String label;

  /// Book page index (licence / national ID / passport).
  final int? pageIndex;

  /// Vault checklist item id when assigning across Documents rows.
  final String? checklistItemId;
}

/// One refined scan page (or PDF file) mapped to a target slot.
class WorkspaceScanAssignment {
  const WorkspaceScanAssignment({
    required this.slot,
    required this.bytes,
    this.fileName,
    this.contentType,
  });

  final WorkspaceScanTargetSlot slot;
  final Uint8List bytes;

  /// When set (e.g. PDF from Files), callers should keep this name on upload.
  final String? fileName;

  /// When set, callers should keep this MIME on upload (default image/png).
  final String? contentType;
}

/// Auto-map scan pages onto consecutive targets starting at [startIndex].
///
/// Why: opening licence Front and capturing two pages should fill Front then
/// Back without a second Scan session.
List<int?> autoAssignScanToTargets({
  required int scanCount,
  required int targetCount,
  required int startIndex,
}) {
  if (scanCount <= 0 || targetCount <= 0) return const [];
  final start = startIndex.clamp(0, targetCount - 1);
  return List<int?>.generate(scanCount, (i) {
    final t = start + i;
    if (t >= targetCount) return null;
    return t;
  });
}

/// Review scans, edit each, and assign to document parts before save.
class WorkspaceDocumentScanAssignScreen extends StatefulWidget {
  const WorkspaceDocumentScanAssignScreen({
    super.key,
    required this.scans,
    required this.targets,
    this.startTargetIndex = 0,
    this.title = 'Assign scans',
  });

  final List<Uint8List> scans;
  final List<WorkspaceScanTargetSlot> targets;
  final int startTargetIndex;
  final String title;

  static Future<List<WorkspaceScanAssignment>?> open(
    BuildContext context, {
    required List<Uint8List> scans,
    required List<WorkspaceScanTargetSlot> targets,
    int startTargetIndex = 0,
    String title = 'Assign scans',
  }) {
    if (scans.isEmpty || targets.isEmpty) {
      return Future<List<WorkspaceScanAssignment>?>.value(null);
    }
    return Navigator.of(context).push<List<WorkspaceScanAssignment>>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => WorkspaceDocumentScanAssignScreen(
          scans: scans,
          targets: targets,
          startTargetIndex: startTargetIndex,
          title: title,
        ),
      ),
    );
  }

  @override
  State<WorkspaceDocumentScanAssignScreen> createState() =>
      _WorkspaceDocumentScanAssignScreenState();
}

class _WorkspaceDocumentScanAssignScreenState
    extends State<WorkspaceDocumentScanAssignScreen> {
  late List<Uint8List> _bytes;

  /// Per scan: index into [widget.targets], or null = skip / unassigned.
  late List<int?> _targetForScan;
  int _selected = 0;

  @override
  void initState() {
    super.initState();
    _bytes = List<Uint8List>.from(widget.scans);
    _targetForScan = autoAssignScanToTargets(
      scanCount: _bytes.length,
      targetCount: widget.targets.length,
      startIndex: widget.startTargetIndex,
    );
  }

  Future<void> _editSelected() async {
    final edited = await WorkspaceDocumentRefineScreen.open(
      context,
      bytes: _bytes[_selected],
      title: 'Scan ${_selected + 1}',
    );
    if (edited == null || !mounted) return;
    setState(() => _bytes[_selected] = edited);
  }

  void _save() {
    final used = <int>{};
    final out = <WorkspaceScanAssignment>[];
    for (var i = 0; i < _bytes.length; i++) {
      final t = _targetForScan[i];
      if (t == null) continue;
      if (used.contains(t)) {
        TopNoticeMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Two scans point at ${widget.targets[t].label}. '
              'Pick different parts or skip one.',
            ),
          ),
        );
        return;
      }
      used.add(t);
      out.add(
        WorkspaceScanAssignment(
          slot: widget.targets[t],
          bytes: _bytes[i],
        ),
      );
    }
    if (out.isEmpty) {
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Assign at least one scan to a document part.')),
      );
      return;
    }
    Navigator.pop(context, out);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back, color: Colors.white),
        ),
        title: Text(widget.title),
        actions: [
          TextButton(
            onPressed: _save,
            child: const Text('Save all', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Text(
              'Pages are filled in order from the part you opened. '
              'Change the dropdown to assign a scan to another part, or Skip.',
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: Colors.white70),
            ),
          ),
          Expanded(
            child: Center(
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 4,
                child: Image.memory(
                  _bytes[_selected],
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              color: const Color(0xFF121212),
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: 88,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _bytes.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, i) {
                        final selected = i == _selected;
                        return InkWell(
                          onTap: () => setState(() => _selected = i),
                          borderRadius: BorderRadius.circular(8),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            width: 72,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: selected
                                    ? scheme.primary
                                    : Colors.white24,
                                width: selected ? 2.5 : 1,
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Image.memory(
                              _bytes[i],
                              fit: BoxFit.cover,
                              gaplessPlayback: true,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Scan ${_selected + 1} goes to',
                    style: const TextStyle(color: Colors.white70),
                  ),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<int?>(
                    // ignore: deprecated_member_use
                    value: _targetForScan[_selected],
                    dropdownColor: const Color(0xFF1E1E1E),
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.white.withValues(alpha: 0.08),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    items: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('Skip this scan'),
                      ),
                      for (var t = 0; t < widget.targets.length; t++)
                        DropdownMenuItem<int?>(
                          value: t,
                          child: Text(widget.targets[t].label),
                        ),
                    ],
                    onChanged: (v) => setState(
                      () => _targetForScan[_selected] = v,
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _editSelected,
                    icon: const Icon(Icons.tune),
                    label: Text(
                      'Edit scan ${_selected + 1} · colour, crop, edges',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
