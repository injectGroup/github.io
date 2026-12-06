import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:gudgide/features/workspace/workspace_document_refine_math.dart';

/// Refine a captured document: corner crop, rotate, Drive-style filters.
///
/// Why: Android ML Kit already offers Google’s scan UI; iOS / web / camera /
/// gallery need the same crop · rotate · filter step before vault upload.
class WorkspaceDocumentRefineScreen extends StatefulWidget {
  const WorkspaceDocumentRefineScreen({
    super.key,
    required this.bytes,
    this.title = 'Edit scan',
  });

  final Uint8List bytes;
  final String title;

  static Future<Uint8List?> open(
    BuildContext context, {
    required Uint8List bytes,
    String title = 'Edit scan',
  }) {
    return Navigator.of(context).push<Uint8List>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => WorkspaceDocumentRefineScreen(
          bytes: bytes,
          title: title,
        ),
      ),
    );
  }

  @override
  State<WorkspaceDocumentRefineScreen> createState() =>
      _WorkspaceDocumentRefineScreenState();
}

class _WorkspaceDocumentRefineScreenState
    extends State<WorkspaceDocumentRefineScreen> {
  ui.Image? _image;
  Uint8List? _previewBytes;
  bool _loading = true;
  bool _saving = false;
  bool _rotating = false;
  String? _error;
  DocumentRefineQuad _quad = DocumentRefineQuad.inset();
  DocumentRefineFilter _filter = DocumentRefineFilter.original;
  int? _dragCorner;

  @override
  void initState() {
    super.initState();
    _decode(widget.bytes);
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  Future<void> _decode(Uint8List bytes) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      if (!mounted) {
        frame.image.dispose();
        return;
      }
      _image?.dispose();
      setState(() {
        _image = frame.image;
        _previewBytes = bytes;
        _quad = DocumentRefineQuad.inset();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not read this image.';
      });
    }
  }

  Future<void> _rotate({required bool clockwise}) async {
    final src = _image;
    if (src == null || _rotating || _saving) return;
    setState(() => _rotating = true);
    try {
      final rotated = clockwise
          ? await DocumentRefineMath.rotateImageCw(src)
          : await DocumentRefineMath.rotateImageCcw(src);
      final bd = await rotated.toByteData(format: ui.ImageByteFormat.png);
      if (bd == null) {
        rotated.dispose();
        throw StateError('rotate_encode_failed');
      }
      final bytes = bd.buffer.asUint8List();
      if (!mounted) {
        rotated.dispose();
        return;
      }
      src.dispose();
      setState(() {
        _image = rotated;
        _previewBytes = bytes;
        _quad = clockwise
            ? DocumentRefineMath.rotateCw(_quad)
            : DocumentRefineMath.rotateCcw(_quad);
        _rotating = false;
      });
    } catch (e) {
      debugPrint('workspace_doc_refine_rotate: $e');
      if (!mounted) return;
      setState(() {
        _rotating = false;
        _error = 'Could not rotate this image.';
      });
    }
  }

  Future<void> _save() async {
    final src = _image;
    if (src == null || _saving) return;
    setState(() => _saving = true);
    try {
      final out = await DocumentRefineMath.warpToPng(
        src: src,
        quad: _quad,
        filter: _filter,
      );
      if (!mounted) return;
      Navigator.of(context).pop(out);
    } catch (e) {
      debugPrint('workspace_doc_refine: $e');
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not save the edited scan.';
      });
    }
  }

  String _filterLabel(DocumentRefineFilter f) {
    return switch (f) {
      DocumentRefineFilter.original => 'Original',
      DocumentRefineFilter.auto => 'Auto',
      DocumentRefineFilter.grayscale => 'Grayscale',
      DocumentRefineFilter.blackAndWhite => 'B&W',
    };
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final busy = _saving || _rotating || _loading;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back, color: Colors.white),
        ),
        title: Text(widget.title),
        actions: [
          TextButton(
            onPressed: busy || _image == null ? null : _save,
            child: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text(
                    'Done',
                    style: TextStyle(color: Colors.white),
                  ),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null && _image == null
              ? Center(
                  child: Text(
                    _error!,
                    style: const TextStyle(color: Colors.white),
                  ),
                )
              : Column(
                  children: [
                    if (_error != null)
                      MaterialBanner(
                        content: Text(_error!),
                        actions: [
                          TextButton(
                            onPressed: () => setState(() => _error = null),
                            child: const Text('OK'),
                          ),
                        ],
                      ),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final img = _image;
                          final viewport = Size(
                            constraints.maxWidth,
                            constraints.maxHeight,
                          );
                          final fitted = img == null
                              ? Rect.zero
                              : DocumentRefineMath.containRect(
                                  Size(
                                    img.width.toDouble(),
                                    img.height.toDouble(),
                                  ),
                                  viewport,
                                );
                          final matrix =
                              DocumentRefineMath.colorMatrix(_filter);
                          Widget image = _previewBytes == null
                              ? const SizedBox.shrink()
                              : Image.memory(
                                  _previewBytes!,
                                  fit: BoxFit.contain,
                                  width: fitted.width,
                                  height: fitted.height,
                                  gaplessPlayback: true,
                                );
                          if (matrix != null) {
                            image = ColorFiltered(
                              colorFilter: ColorFilter.matrix(matrix),
                              child: image,
                            );
                          }
                          return GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onPanStart: (d) {
                              final hit = DocumentRefineMath.hitTestCorner(
                                local: d.localPosition,
                                quad: _quad,
                                fitted: fitted,
                              );
                              setState(() => _dragCorner = hit);
                            },
                            onPanUpdate: (d) {
                              final i = _dragCorner;
                              if (i == null) return;
                              final norm = DocumentRefineMath.displayToNorm(
                                d.localPosition,
                                fitted,
                              );
                              final next = DocumentRefineMath.clampCorner(
                                index: i,
                                raw: norm,
                                current: _quad,
                              );
                              setState(
                                () => _quad = _quad.withCorner(i, next),
                              );
                            },
                            onPanEnd: (_) => setState(() => _dragCorner = null),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                ColoredBox(
                                  color: scheme.surfaceContainerHighest
                                      .withValues(alpha: 0.2),
                                ),
                                Positioned.fromRect(
                                  rect: fitted,
                                  child: image,
                                ),
                                CustomPaint(
                                  painter: _DocumentCropOverlayPainter(
                                    quad: _quad,
                                    fitted: fitted,
                                    accent: scheme.primary,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                    SafeArea(
                      top: false,
                      child: Container(
                        color: const Color(0xFF121212),
                        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Drag the corners to crop · rotate · pick a filter',
                              textAlign: TextAlign.center,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: Colors.white70),
                            ),
                            const SizedBox(height: 10),
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  for (final f in DocumentRefineFilter.values)
                                    Padding(
                                      padding: const EdgeInsets.only(right: 8),
                                      child: FilterChip(
                                        label: Text(_filterLabel(f)),
                                        selected: _filter == f,
                                        showCheckmark: false,
                                        onSelected: busy
                                            ? null
                                            : (_) =>
                                                setState(() => _filter = f),
                                        // Why: unselected ChoiceChip labels were
                                        // invisible on the dark bar until selected.
                                        selectedColor: scheme.primary,
                                        backgroundColor: const Color(0xFF2A2A2A),
                                        side: BorderSide(
                                          color: _filter == f
                                              ? scheme.primary
                                              : Colors.white54,
                                        ),
                                        labelStyle: TextStyle(
                                          color: _filter == f
                                              ? scheme.onPrimary
                                              : Colors.white,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: busy
                                        ? null
                                        : () => _rotate(clockwise: false),
                                    icon: const Icon(
                                      Icons.rotate_left,
                                      color: Colors.white,
                                    ),
                                    label: const Text('Rotate left'),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: Colors.white,
                                      side: BorderSide(
                                        color: Colors.white.withValues(
                                          alpha: 0.35,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: busy
                                        ? null
                                        : () => _rotate(clockwise: true),
                                    icon: const Icon(
                                      Icons.rotate_right,
                                      color: Colors.white,
                                    ),
                                    label: const Text('Rotate right'),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: Colors.white,
                                      side: BorderSide(
                                        color: Colors.white.withValues(
                                          alpha: 0.35,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            TextButton(
                              onPressed: busy
                                  ? null
                                  : () => setState(
                                        () => _quad = DocumentRefineQuad.inset(),
                                      ),
                              child: const Text(
                                'Reset crop',
                                style: TextStyle(color: Colors.white70),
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

class _DocumentCropOverlayPainter extends CustomPainter {
  _DocumentCropOverlayPainter({
    required this.quad,
    required this.fitted,
    required this.accent,
  });

  final DocumentRefineQuad quad;
  final Rect fitted;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    if (fitted == Rect.zero) return;
    final points = [
      for (final c in quad.corners)
        DocumentRefineMath.normToDisplay(c, fitted),
    ];
    final path = Path()..addPolygon(points, true);

    // Dim outside the crop polygon.
    final dim = Path()
      ..addRect(Offset.zero & size)
      ..addPath(path, Offset.zero)
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(
      dim,
      Paint()..color = Colors.black.withValues(alpha: 0.55),
    );

    canvas.drawPath(
      path,
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );

    final handleFill = Paint()..color = Colors.white;
    final handleStroke = Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final p in points) {
      canvas.drawCircle(p, 11, handleFill);
      canvas.drawCircle(p, 11, handleStroke);
    }
  }

  @override
  bool shouldRepaint(covariant _DocumentCropOverlayPainter oldDelegate) {
    return oldDelegate.quad != quad ||
        oldDelegate.fitted != fitted ||
        oldDelegate.accent != accent;
  }
}
