import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';

/// Refine a captured document: crop, rotate, optional high-contrast pass.
///
/// Why: iOS / web lack ML Kit Document Scanner; this mirrors Google Drive’s
/// post-capture crop/rotate/filter step without claiming edge AI on those platforms.
class WorkspaceDocumentRefineScreen extends StatefulWidget {
  const WorkspaceDocumentRefineScreen({
    super.key,
    required this.bytes,
    this.title = 'Refine document',
  });

  final Uint8List bytes;
  final String title;

  static Future<Uint8List?> open(
    BuildContext context, {
    required Uint8List bytes,
    String title = 'Refine document',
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
  bool _loading = true;
  bool _saving = false;
  String? _error;
  int _quarterTurns = 0;
  bool _highContrast = false;

  /// Normalized crop inset (0–0.45) from each edge — simple edge trim.
  double _inset = 0.02;

  @override
  void initState() {
    super.initState();
    _decode();
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  Future<void> _decode() async {
    try {
      final codec = await ui.instantiateImageCodec(widget.bytes);
      final frame = await codec.getNextFrame();
      if (!mounted) {
        frame.image.dispose();
        return;
      }
      setState(() {
        _image = frame.image;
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

  Future<void> _save() async {
    final src = _image;
    if (src == null) return;
    setState(() => _saving = true);
    try {
      final turns = _quarterTurns % 4;
      final rotatedW = turns.isOdd ? src.height : src.width;
      final rotatedH = turns.isOdd ? src.width : src.height;
      final outW = math.max(
        1,
        rotatedW - (rotatedW * _inset).round().clamp(0, rotatedW ~/ 3) * 2,
      );
      final outH = math.max(
        1,
        rotatedH - (rotatedH * _inset).round().clamp(0, rotatedH ~/ 3) * 2,
      );

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.translate(outW / 2, outH / 2);
      canvas.rotate(turns * math.pi / 2);
      final drawW = turns.isOdd ? outH.toDouble() : outW.toDouble();
      final drawH = turns.isOdd ? outW.toDouble() : outH.toDouble();
      // Why: crop insets are applied in original image space before rotation.
      final origInsetX = (src.width * _inset).round().clamp(0, src.width ~/ 3);
      final origInsetY =
          (src.height * _inset).round().clamp(0, src.height ~/ 3);
      final origSrc = Rect.fromLTWH(
        origInsetX.toDouble(),
        origInsetY.toDouble(),
        (src.width - origInsetX * 2).toDouble(),
        (src.height - origInsetY * 2).toDouble(),
      );
      final paint = Paint()
        ..filterQuality = FilterQuality.high
        ..colorFilter = _highContrast
            ? const ColorFilter.matrix(<double>[
                1.4, 0, 0, 0, -40,
                0, 1.4, 0, 0, -40,
                0, 0, 1.4, 0, -40,
                0, 0, 0, 1, 0,
              ])
            : null;
      canvas.drawImageRect(
        src,
        origSrc,
        Rect.fromCenter(
          center: Offset.zero,
          width: drawW,
          height: drawH,
        ),
        paint,
      );
      final picture = recorder.endRecording();
      final out = await picture.toImage(outW, outH);
      final bd = await out.toByteData(format: ui.ImageByteFormat.png);
      out.dispose();
      picture.dispose();
      if (bd == null) throw StateError('encode_failed');
      if (!mounted) return;
      Navigator.of(context).pop(bd.buffer.asUint8List());
    } catch (e) {
      debugPrint('workspace_doc_refine: $e');
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not save the refined image.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          TextButton(
            onPressed: _saving || _image == null ? null : _save,
            child: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Use photo'),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : Column(
                  children: [
                    Expanded(
                      child: ColoredBox(
                        color: scheme.surfaceContainerHighest,
                        child: Center(
                            child: RotatedBox(
                            quarterTurns: _quarterTurns,
                            child: Padding(
                              padding: EdgeInsets.all(
                                24 + (_inset * 80),
                              ),
                              child: _highContrast
                                  ? ColorFiltered(
                                      colorFilter: const ColorFilter.matrix(
                                        <double>[
                                          1.4, 0, 0, 0, -40,
                                          0, 1.4, 0, 0, -40,
                                          0, 0, 1.4, 0, -40,
                                          0, 0, 0, 1, 0,
                                        ],
                                      ),
                                      child: Image.memory(
                                        widget.bytes,
                                        fit: BoxFit.contain,
                                      ),
                                    )
                                  : Image.memory(
                                      widget.bytes,
                                      fit: BoxFit.contain,
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Trim edges',
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                            Slider(
                              value: _inset,
                              min: 0,
                              max: 0.2,
                              label: '${(_inset * 100).round()}%',
                              onChanged: (v) => setState(() => _inset = v),
                            ),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: () => setState(
                                    () => _quarterTurns = (_quarterTurns + 1) % 4,
                                  ),
                                  icon: const AppIcon(GudgideIcon.refresh, size: 18),
                                  label: const Text('Rotate'),
                                ),
                                FilterChip(
                                  label: const Text('High contrast'),
                                  selected: _highContrast,
                                  onSelected: (v) =>
                                      setState(() => _highContrast = v),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'On Android, Scan document uses Google’s edge detection. '
                              'Here you can trim, rotate, and boost contrast before saving.',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: scheme.onSurfaceVariant),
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
