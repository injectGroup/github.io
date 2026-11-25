import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:gudgide/features/workspace/workspace_document_capture.dart';
import 'package:gudgide/features/workspace/workspace_document_refine_screen.dart';

/// After a multi-page native scan: pick a page, edit crop/filters, confirm.
///
/// Why: Google Drive finishes the camera session first, then lets you edit
/// colour / crop / edges on the captured pages before saving.
class WorkspaceDocumentScanReviewScreen extends StatefulWidget {
  const WorkspaceDocumentScanReviewScreen({
    super.key,
    required this.pages,
    this.title = 'Edit scans',
  });

  final List<WorkspaceDocCaptureResult> pages;
  final String title;

  /// Returns the refined bytes for the page the member confirms.
  static Future<Uint8List?> open(
    BuildContext context, {
    required List<WorkspaceDocCaptureResult> pages,
    String title = 'Edit scans',
  }) {
    if (pages.isEmpty) return Future<Uint8List?>.value(null);
    if (pages.length == 1) {
      return WorkspaceDocumentRefineScreen.open(
        context,
        bytes: pages.first.bytes,
        title: title,
      );
    }
    return Navigator.of(context).push<Uint8List>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => WorkspaceDocumentScanReviewScreen(
          pages: pages,
          title: title,
        ),
      ),
    );
  }

  @override
  State<WorkspaceDocumentScanReviewScreen> createState() =>
      _WorkspaceDocumentScanReviewScreenState();
}

class _WorkspaceDocumentScanReviewScreenState
    extends State<WorkspaceDocumentScanReviewScreen> {
  late final List<Uint8List> _bytes;
  int _selected = 0;

  @override
  void initState() {
    super.initState();
    _bytes = [for (final p in widget.pages) p.bytes];
  }

  Future<void> _editSelected() async {
    final edited = await WorkspaceDocumentRefineScreen.open(
      context,
      bytes: _bytes[_selected],
      title: 'Page ${_selected + 1}',
    );
    if (edited == null || !mounted) return;
    setState(() => _bytes[_selected] = edited);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(widget.title),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, _bytes[_selected]),
            child: const Text('Use page'),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Text(
              'Tap a page, then Edit for colour, black & white, crop, and edges. '
              'Use page saves the selected scan.',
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
                  FilledButton.icon(
                    onPressed: _editSelected,
                    icon: const Icon(Icons.tune),
                    label: Text(
                      'Edit page ${_selected + 1} · colour, crop, edges',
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
