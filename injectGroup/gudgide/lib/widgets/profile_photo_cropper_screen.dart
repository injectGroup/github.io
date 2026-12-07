import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/features/workspace/workspace_document_capture.dart';
import 'package:gudgide/features/workspace/workspace_document_pickers.dart';
import 'package:gudgide/features/workspace/workspace_document_scan_flow.dart';
import 'package:gudgide/widgets/app_icon.dart';

/// Pure geometry for the square profile-photo crop.
///
/// Why: kept free of widgets so pan/zoom clamping and the source rectangle are
/// unit-testable without a rendered image.
abstract final class ProfilePhotoCropMath {
  static const double minZoom = 1;
  static const double maxZoom = 6;

  /// Displayed image size when its short side exactly fills [cropSide] at zoom 1.
  static Size displaySize(Size image, double cropSide, double zoom) {
    final scale = cropSide / math.min(image.width, image.height) * zoom;
    return Size(image.width * scale, image.height * scale);
  }

  /// Keeps the image covering the whole crop window (no empty edges).
  ///
  /// [offset] is the image centre relative to the crop centre, in screen px.
  static Offset clampOffset(Offset offset, Size display, double cropSide) {
    final maxX = math.max(0.0, (display.width - cropSide) / 2);
    final maxY = math.max(0.0, (display.height - cropSide) / 2);
    return Offset(
      offset.dx.clamp(-maxX, maxX).toDouble(),
      offset.dy.clamp(-maxY, maxY).toDouble(),
    );
  }

  /// Region of the source image (in image pixels) visible inside the crop window.
  static Rect sourceRect({
    required Size image,
    required double cropSide,
    required double zoom,
    required Offset offset,
  }) {
    final display = displaySize(image, cropSide, zoom);
    final scale = display.width / image.width;
    final side = cropSide / scale;
    final left = (display.width / 2 - cropSide / 2 - offset.dx) / scale;
    final top = (display.height / 2 - cropSide / 2 - offset.dy) / scale;
    return Rect.fromLTWH(
      left.clamp(0.0, image.width - side).toDouble(),
      top.clamp(0.0, image.height - side).toDouble(),
      side,
      side,
    );
  }
}

/// Full-screen profile photo editor: pan, zoom, crop a square, save.
///
/// Returns the cropped PNG bytes, or null when the member cancels.
class ProfilePhotoCropperScreen extends StatefulWidget {
  const ProfilePhotoCropperScreen({super.key, this.image});

  /// Current photo; null opens the empty state with a "Choose photo" action.
  final ImageProvider? image;

  static Future<Uint8List?> open(BuildContext context, {ImageProvider? image}) {
    return Navigator.of(context).push<Uint8List>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => ProfilePhotoCropperScreen(image: image),
      ),
    );
  }

  @override
  State<ProfilePhotoCropperScreen> createState() =>
      _ProfilePhotoCropperScreenState();
}

class _ProfilePhotoCropperScreenState extends State<ProfilePhotoCropperScreen> {
  // Why: the cropped upload stays under the 3 MB IdentityUploadService limit;
  // the smaller size is a fallback for very detailed photos.
  static const _outputSides = [800, 512];
  static const _maxUploadBytes = 3 * 1024 * 1024;

  ImageStream? _stream;
  ImageStreamListener? _listener;
  ImageInfo? _info;
  bool _loading = false;
  bool _saving = false;
  String? _error;

  double _zoom = ProfilePhotoCropMath.minZoom;
  Offset _offset = Offset.zero;
  double _gestureStartZoom = 1;
  Offset _gestureStartOffset = Offset.zero;
  Offset _gestureStartFocal = Offset.zero;

  Size _areaSize = Size.zero;

  Size? get _imageSize {
    final info = _info;
    if (info == null) return null;
    return Size(info.image.width.toDouble(), info.image.height.toDouble());
  }

  double get _cropSide =>
      math.max(1, math.min(_areaSize.width - 32, _areaSize.height - 32));

  @override
  void initState() {
    super.initState();
    final provider = widget.image;
    if (provider != null) _resolve(provider);
  }

  @override
  void dispose() {
    _detachStream();
    _info?.dispose();
    super.dispose();
  }

  void _detachStream() {
    final listener = _listener;
    if (listener != null) _stream?.removeListener(listener);
    _stream = null;
    _listener = null;
  }

  void _resolve(ImageProvider provider) {
    _detachStream();
    setState(() {
      _loading = true;
      _error = null;
    });
    final stream = provider.resolve(ImageConfiguration.empty);
    final listener = ImageStreamListener(
      (info, _) {
        if (!mounted) return;
        final previous = _info;
        setState(() {
          _info = info.clone();
          _loading = false;
          _zoom = ProfilePhotoCropMath.minZoom;
          _offset = Offset.zero;
        });
        previous?.dispose();
      },
      onError: (error, stackTrace) {
        if (!mounted) return;
        // Why: on web a saved photo can fail to decode (storage CORS); the
        // member can still pick a fresh one from the gallery.
        debugPrint('profile_photo_crop_load_failed error=$error');
        setState(() {
          _loading = false;
          _error = 'This photo could not be opened for editing.';
        });
      },
    );
    _stream = stream;
    _listener = listener;
    stream.addListener(listener);
  }

  Future<void> _pickPhoto() async {
    try {
      final captureKind =
          await WorkspaceDocumentPickers.promptCaptureKind(context);
      if (captureKind == null || !mounted) return;
      final kind = workspaceDocCaptureKindFromChoice(captureKind);
      if (kind == WorkspaceDocCaptureKind.video ||
          kind == WorkspaceDocCaptureKind.files) {
        // Cropper has no SessionState — member should attach from chat/Documents.
        setState(
          () => _error =
              'Save video or PDF from chat attach or Workspace → Documents. '
              'Use Scan, Take photo, or Gallery for your profile picture.',
        );
        return;
      }
      final captured = await WorkspaceDocumentScanFlow.captureAndEdit(
        context,
        kind: kind,
        editTitle: 'Edit profile photo',
      );
      if (captured == null || !mounted) return;
      if (!captured.isImage || captured.bytes.isEmpty) {
        setState(() => _error = 'Use an image for your profile picture.');
        return;
      }
      _resolve(MemoryImage(captured.bytes));
    } catch (e) {
      debugPrint('profile_photo_crop_pick_failed error=$e');
      if (!mounted) return;
      setState(() => _error = 'Could not open that photo — try again.');
    }
  }

  void _onScaleStart(ScaleStartDetails d) {
    _gestureStartZoom = _zoom;
    _gestureStartOffset = _offset;
    _gestureStartFocal = d.localFocalPoint;
  }

  void _onScaleUpdate(ScaleUpdateDetails d) {
    // Keeps the image point under the fingers fixed while zooming.
    final center = _areaSize.center(Offset.zero);
    final nextZoom = (_gestureStartZoom * d.scale)
        .clamp(ProfilePhotoCropMath.minZoom, ProfilePhotoCropMath.maxZoom)
        .toDouble();
    final ratio = nextZoom / _gestureStartZoom;
    final grabbed = _gestureStartFocal - (center + _gestureStartOffset);
    _applyTransform(nextZoom, d.localFocalPoint - center - grabbed * ratio);
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    final next = (_zoom - event.scrollDelta.dy / 400)
        .clamp(ProfilePhotoCropMath.minZoom, ProfilePhotoCropMath.maxZoom)
        .toDouble();
    _setZoomAroundCenter(next);
  }

  void _setZoomAroundCenter(double nextZoom) {
    _applyTransform(nextZoom, _offset * (nextZoom / _zoom));
  }

  void _applyTransform(double zoom, Offset offset) {
    final image = _imageSize;
    if (image == null) return;
    final display = ProfilePhotoCropMath.displaySize(image, _cropSide, zoom);
    setState(() {
      _zoom = zoom;
      _offset = ProfilePhotoCropMath.clampOffset(offset, display, _cropSide);
    });
  }

  Future<Uint8List?> _renderCrop(
    ui.Image image,
    Rect source,
    int maxSide,
  ) async {
    final side = math.max(1, math.min(maxSide, source.width.round()));
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawImageRect(
      image,
      source,
      Rect.fromLTWH(0, 0, side.toDouble(), side.toDouble()),
      Paint()..filterQuality = FilterQuality.high,
    );
    final picture = recorder.endRecording();
    final rendered = await picture.toImage(side, side);
    try {
      final data = await rendered.toByteData(format: ui.ImageByteFormat.png);
      return data?.buffer.asUint8List();
    } finally {
      rendered.dispose();
      picture.dispose();
    }
  }

  Future<void> _save() async {
    final info = _info;
    final imageSize = _imageSize;
    if (info == null || imageSize == null || _saving) return;
    setState(() => _saving = true);
    try {
      final source = ProfilePhotoCropMath.sourceRect(
        image: imageSize,
        cropSide: _cropSide,
        zoom: _zoom,
        offset: _offset,
      );
      Uint8List? bytes;
      for (final side in _outputSides) {
        bytes = await _renderCrop(info.image, source, side);
        if (bytes != null && bytes.lengthInBytes <= _maxUploadBytes) break;
      }
      if (!mounted) return;
      if (bytes == null || bytes.isEmpty) {
        throw StateError('crop_encode_failed');
      }
      Navigator.of(context).pop(bytes);
    } catch (e) {
      debugPrint('profile_photo_crop_save_failed error=$e');
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not crop this photo — try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasImage = _info != null;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Profile photo'),
        leading: IconButton(
          tooltip: 'Close',
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          icon: const AppIcon(GudgideIcon.close, color: Colors.white),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  _areaSize = constraints.biggest;
                  if (_loading) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (!hasImage) {
                    return _EmptyState(
                      message: _error ?? 'Add a photo, then drag and zoom to choose the part you want.',
                      isError: _error != null,
                    );
                  }
                  return _CropViewport(
                    image: _info!.image,
                    areaSize: _areaSize,
                    cropSide: _cropSide,
                    zoom: _zoom,
                    offset: _offset,
                    onScaleStart: _onScaleStart,
                    onScaleUpdate: _onScaleUpdate,
                    onPointerSignal: _onPointerSignal,
                  );
                },
              ),
            ),
            if (hasImage && _error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                child: Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: scheme.error),
                ),
              ),
            if (hasImage)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  children: [
                    const AppIcon(
                      GudgideIcon.image,
                      size: 16,
                      color: Colors.white70,
                    ),
                    Expanded(
                      child: Slider(
                        min: ProfilePhotoCropMath.minZoom,
                        max: ProfilePhotoCropMath.maxZoom,
                        value: _zoom,
                        label: 'Zoom',
                        semanticFormatterCallback: (v) =>
                            'Zoom ${v.toStringAsFixed(1)} times',
                        onChanged: _saving ? null : _setZoomAroundCenter,
                      ),
                    ),
                    const AppIcon(
                      GudgideIcon.image,
                      size: 28,
                      color: Colors.white70,
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _saving ? null : _pickPhoto,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white54),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: const StadiumBorder(),
                      ),
                      child: Text(hasImage ? 'Choose another' : 'Choose photo'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: hasImage && !_saving ? _save : null,
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: const StadiumBorder(),
                      ),
                      child: _saving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Save'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.message, required this.isError});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppIcon(GudgideIcon.camera, size: 48, color: Colors.white70),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: isError ? scheme.error : Colors.white70),
            ),
          ],
        ),
      ),
    );
  }
}

class _CropViewport extends StatelessWidget {
  const _CropViewport({
    required this.image,
    required this.areaSize,
    required this.cropSide,
    required this.zoom,
    required this.offset,
    required this.onScaleStart,
    required this.onScaleUpdate,
    required this.onPointerSignal,
  });

  final ui.Image image;
  final Size areaSize;
  final double cropSide;
  final double zoom;
  final Offset offset;
  final GestureScaleStartCallback onScaleStart;
  final GestureScaleUpdateCallback onScaleUpdate;
  final void Function(PointerSignalEvent event) onPointerSignal;

  @override
  Widget build(BuildContext context) {
    final imageSize = Size(image.width.toDouble(), image.height.toDouble());
    final display = ProfilePhotoCropMath.displaySize(imageSize, cropSide, zoom);
    final center = areaSize.center(Offset.zero);
    final cropRect = Rect.fromCenter(
      center: center,
      width: cropSide,
      height: cropSide,
    );

    return Semantics(
      label: 'Photo editor. Drag to move the photo, pinch or use the zoom slider to resize.',
      child: Listener(
        onPointerSignal: onPointerSignal,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onScaleStart: onScaleStart,
          onScaleUpdate: onScaleUpdate,
          child: Stack(
            children: [
              Positioned(
                left: center.dx + offset.dx - display.width / 2,
                top: center.dy + offset.dy - display.height / 2,
                width: display.width,
                height: display.height,
                child: RawImage(
                  image: image,
                  fit: BoxFit.fill,
                  filterQuality: FilterQuality.medium,
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(painter: _CropFramePainter(cropRect)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CropFramePainter extends CustomPainter {
  const _CropFramePainter(this.cropRect);

  final Rect cropRect;

  // Matches the 12 px corner of the Profile hero avatar tile.
  static const _radius = Radius.circular(12);

  @override
  void paint(Canvas canvas, Size size) {
    final window = RRect.fromRectAndRadius(cropRect, _radius);
    final scrim = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(window);
    canvas.drawPath(
      scrim,
      Paint()..color = Colors.black.withValues(alpha: 0.6),
    );
    canvas.drawRRect(
      window,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_CropFramePainter oldDelegate) =>
      oldDelegate.cropRect != cropRect;
}
