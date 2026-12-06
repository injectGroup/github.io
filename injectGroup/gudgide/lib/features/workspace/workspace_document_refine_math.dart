import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// Document color filters mirroring Google Drive scanner presets.
enum DocumentRefineFilter {
  original,
  auto,
  grayscale,
  blackAndWhite,
}

/// Four normalized corners (0–1) in the current image orientation.
@immutable
class DocumentRefineQuad {
  const DocumentRefineQuad({
    required this.tl,
    required this.tr,
    required this.br,
    required this.bl,
  });

  final Offset tl;
  final Offset tr;
  final Offset br;
  final Offset bl;

  /// Slight inset so handles are visible on a full-bleed capture.
  factory DocumentRefineQuad.inset([double inset = 0.04]) {
    final i = inset.clamp(0.0, 0.4);
    return DocumentRefineQuad(
      tl: Offset(i, i),
      tr: Offset(1 - i, i),
      br: Offset(1 - i, 1 - i),
      bl: Offset(i, 1 - i),
    );
  }

  List<Offset> get corners => [tl, tr, br, bl];

  DocumentRefineQuad copyWith({
    Offset? tl,
    Offset? tr,
    Offset? br,
    Offset? bl,
  }) {
    return DocumentRefineQuad(
      tl: tl ?? this.tl,
      tr: tr ?? this.tr,
      br: br ?? this.br,
      bl: bl ?? this.bl,
    );
  }

  DocumentRefineQuad withCorner(int index, Offset value) {
    switch (index.clamp(0, 3)) {
      case 0:
        return copyWith(tl: value);
      case 1:
        return copyWith(tr: value);
      case 2:
        return copyWith(br: value);
      default:
        return copyWith(bl: value);
    }
  }

  @override
  bool operator ==(Object other) {
    return other is DocumentRefineQuad &&
        other.tl == tl &&
        other.tr == tr &&
        other.br == br &&
        other.bl == bl;
  }

  @override
  int get hashCode => Object.hash(tl, tr, br, bl);
}

/// Pure geometry / warp helpers for the document refine editor.
///
/// Why: keep corner rotation, fit math, and perspective flatten testable
/// without a rendered Flutter tree.
abstract final class DocumentRefineMath {
  static const double minCornerGap = 0.08;

  /// Clockwise 90°: each point (x, y) → (1 − y, x); corners re-labelled.
  static DocumentRefineQuad rotateCw(DocumentRefineQuad q) {
    Offset map(Offset p) => Offset(1 - p.dy, p.dx);
    return DocumentRefineQuad(
      tl: map(q.bl),
      tr: map(q.tl),
      br: map(q.tr),
      bl: map(q.br),
    );
  }

  /// Counter-clockwise 90°.
  static DocumentRefineQuad rotateCcw(DocumentRefineQuad q) {
    Offset map(Offset p) => Offset(p.dy, 1 - p.dx);
    return DocumentRefineQuad(
      tl: map(q.tr),
      tr: map(q.br),
      br: map(q.bl),
      bl: map(q.tl),
    );
  }

  /// Clamp a dragged corner so the quad stays a simple convex-ish document.
  static Offset clampCorner({
    required int index,
    required Offset raw,
    required DocumentRefineQuad current,
  }) {
    final x = raw.dx.clamp(0.0, 1.0).toDouble();
    final y = raw.dy.clamp(0.0, 1.0).toDouble();
    final g = minCornerGap;
    switch (index) {
      case 0: // TL
        return Offset(
          x.clamp(0.0, current.tr.dx - g).toDouble(),
          y.clamp(0.0, current.bl.dy - g).toDouble(),
        );
      case 1: // TR
        return Offset(
          x.clamp(current.tl.dx + g, 1.0).toDouble(),
          y.clamp(0.0, current.br.dy - g).toDouble(),
        );
      case 2: // BR
        return Offset(
          x.clamp(current.bl.dx + g, 1.0).toDouble(),
          y.clamp(current.tr.dy + g, 1.0).toDouble(),
        );
      default: // BL
        return Offset(
          x.clamp(0.0, current.br.dx - g).toDouble(),
          y.clamp(current.tl.dy + g, 1.0).toDouble(),
        );
    }
  }

  /// BoxFit.contain destination for [image] inside [viewport].
  static Rect containRect(Size image, Size viewport) {
    if (image.width <= 0 ||
        image.height <= 0 ||
        viewport.width <= 0 ||
        viewport.height <= 0) {
      return Rect.zero;
    }
    final scale = math.min(
      viewport.width / image.width,
      viewport.height / image.height,
    );
    final w = image.width * scale;
    final h = image.height * scale;
    return Rect.fromLTWH(
      (viewport.width - w) / 2,
      (viewport.height - h) / 2,
      w,
      h,
    );
  }

  static Offset normToDisplay(Offset n, Rect fitted) {
    return Offset(
      fitted.left + n.dx * fitted.width,
      fitted.top + n.dy * fitted.height,
    );
  }

  static Offset displayToNorm(Offset p, Rect fitted) {
    if (fitted.width <= 0 || fitted.height <= 0) return Offset.zero;
    return Offset(
      ((p.dx - fitted.left) / fitted.width).clamp(0.0, 1.0).toDouble(),
      ((p.dy - fitted.top) / fitted.height).clamp(0.0, 1.0).toDouble(),
    );
  }

  /// Nearest corner index within [hitSlop] display px, or null.
  static int? hitTestCorner({
    required Offset local,
    required DocumentRefineQuad quad,
    required Rect fitted,
    double hitSlop = 36,
  }) {
    var best = -1;
    var bestDist = hitSlop;
    for (var i = 0; i < 4; i++) {
      final d = (normToDisplay(quad.corners[i], fitted) - local).distance;
      if (d <= bestDist) {
        bestDist = d;
        best = i;
      }
    }
    return best < 0 ? null : best;
  }

  /// Output size from average edge lengths of the quad in source pixels.
  static Size outputSize(DocumentRefineQuad quad, Size image) {
    Offset px(Offset n) => Offset(n.dx * image.width, n.dy * image.height);
    final tl = px(quad.tl);
    final tr = px(quad.tr);
    final br = px(quad.br);
    final bl = px(quad.bl);
    final top = (tr - tl).distance;
    final bottom = (br - bl).distance;
    final left = (bl - tl).distance;
    final right = (br - tr).distance;
    final w = ((top + bottom) / 2).round().clamp(1, 8000);
    final h = ((left + right) / 2).round().clamp(1, 8000);
    // Why: vault uploads already cap capture width ~2400; keep refine bounded.
    const maxSide = 2400.0;
    final long = math.max(w, h).toDouble();
    if (long <= maxSide) return Size(w.toDouble(), h.toDouble());
    final scale = maxSide / long;
    return Size(
      math.max(1, (w * scale).round()).toDouble(),
      math.max(1, (h * scale).round()).toDouble(),
    );
  }

  /// 5×4 color matrix for [filter] (Flutter ColorFilter.matrix order).
  static List<double>? colorMatrix(DocumentRefineFilter filter) {
    switch (filter) {
      case DocumentRefineFilter.original:
        return null;
      case DocumentRefineFilter.auto:
        // Mild contrast + lift — Drive “auto” style without crushing blacks.
        return const <double>[
          1.35, 0, 0, 0, -28,
          0, 1.35, 0, 0, -28,
          0, 0, 1.35, 0, -28,
          0, 0, 0, 1, 0,
        ];
      case DocumentRefineFilter.grayscale:
        return const <double>[
          0.2126, 0.7152, 0.0722, 0, 0,
          0.2126, 0.7152, 0.0722, 0, 0,
          0.2126, 0.7152, 0.0722, 0, 0,
          0, 0, 0, 1, 0,
        ];
      case DocumentRefineFilter.blackAndWhite:
        // High-contrast B&W for text-heavy paperwork.
        return const <double>[
          0.9, 0.9, 0.9, 0, -140,
          0.9, 0.9, 0.9, 0, -140,
          0.9, 0.9, 0.9, 0, -140,
          0, 0, 0, 1, 0,
        ];
    }
  }

  static int _sampleRgba(
    ByteData src,
    int width,
    int height,
    double x,
    double y,
  ) {
    final x0 = x.floor().clamp(0, width - 1);
    final y0 = y.floor().clamp(0, height - 1);
    final x1 = math.min(x0 + 1, width - 1);
    final y1 = math.min(y0 + 1, height - 1);
    final fx = x - x0;
    final fy = y - y0;

    int px(int ix, int iy) {
      final o = (iy * width + ix) * 4;
      return src.getUint8(o) |
          (src.getUint8(o + 1) << 8) |
          (src.getUint8(o + 2) << 16) |
          (src.getUint8(o + 3) << 24);
    }

    int ch(int c, int shift) => (c >> shift) & 0xff;

    final c00 = px(x0, y0);
    final c10 = px(x1, y0);
    final c01 = px(x0, y1);
    final c11 = px(x1, y1);

    int lerp(int a, int b, double t) => (a + (b - a) * t).round().clamp(0, 255);

    final r = lerp(
      lerp(ch(c00, 0), ch(c10, 0), fx),
      lerp(ch(c01, 0), ch(c11, 0), fx),
      fy,
    );
    final g = lerp(
      lerp(ch(c00, 8), ch(c10, 8), fx),
      lerp(ch(c01, 8), ch(c11, 8), fx),
      fy,
    );
    final b = lerp(
      lerp(ch(c00, 16), ch(c10, 16), fx),
      lerp(ch(c01, 16), ch(c11, 16), fx),
      fy,
    );
    final a = lerp(
      lerp(ch(c00, 24), ch(c10, 24), fx),
      lerp(ch(c01, 24), ch(c11, 24), fx),
      fy,
    );
    return r | (g << 8) | (b << 16) | (a << 24);
  }

  static int _applyMatrix(int rgba, List<double>? matrix) {
    if (matrix == null) return rgba;
    final r = rgba & 0xff;
    final g = (rgba >> 8) & 0xff;
    final b = (rgba >> 16) & 0xff;
    final a = (rgba >> 24) & 0xff;
    int ch(int i) {
      final v = matrix[i] * r +
          matrix[i + 1] * g +
          matrix[i + 2] * b +
          matrix[i + 3] * a +
          matrix[i + 4];
      return v.round().clamp(0, 255);
    }

    return ch(0) | (ch(5) << 8) | (ch(10) << 16) | (ch(15) << 24);
  }

  /// Flatten [quad] from [src] into a rectangular PNG (perspective bilinear).
  static Future<Uint8List> warpToPng({
    required ui.Image src,
    required DocumentRefineQuad quad,
    required DocumentRefineFilter filter,
  }) async {
    final bd = await src.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (bd == null) throw StateError('document_refine_read_failed');
    final sw = src.width;
    final sh = src.height;
    final out = outputSize(quad, Size(sw.toDouble(), sh.toDouble()));
    final ow = out.width.round().clamp(1, 8000);
    final oh = out.height.round().clamp(1, 8000);

    Offset px(Offset n) => Offset(n.dx * (sw - 1), n.dy * (sh - 1));
    final tl = px(quad.tl);
    final tr = px(quad.tr);
    final br = px(quad.br);
    final bl = px(quad.bl);

    final matrix = colorMatrix(filter);
    final outBytes = ByteData(ow * oh * 4);

    for (var y = 0; y < oh; y++) {
      final v = oh == 1 ? 0.0 : y / (oh - 1);
      final left = Offset(
        tl.dx + (bl.dx - tl.dx) * v,
        tl.dy + (bl.dy - tl.dy) * v,
      );
      final right = Offset(
        tr.dx + (br.dx - tr.dx) * v,
        tr.dy + (br.dy - tr.dy) * v,
      );
      for (var x = 0; x < ow; x++) {
        final u = ow == 1 ? 0.0 : x / (ow - 1);
        final sx = left.dx + (right.dx - left.dx) * u;
        final sy = left.dy + (right.dy - left.dy) * u;
        final rgba = _applyMatrix(
          _sampleRgba(bd, sw, sh, sx, sy),
          matrix,
        );
        final o = (y * ow + x) * 4;
        outBytes.setUint8(o, rgba & 0xff);
        outBytes.setUint8(o + 1, (rgba >> 8) & 0xff);
        outBytes.setUint8(o + 2, (rgba >> 16) & 0xff);
        outBytes.setUint8(o + 3, (rgba >> 24) & 0xff);
      }
    }

    final warped = await _rgbaToImage(outBytes, ow, oh);
    try {
      final png = await warped.toByteData(format: ui.ImageByteFormat.png);
      if (png == null) throw StateError('document_refine_encode_failed');
      return png.buffer.asUint8List();
    } finally {
      warped.dispose();
    }
  }

  static Future<ui.Image> _rgbaToImage(ByteData rgba, int w, int h) {
    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      rgba.buffer.asUint8List(rgba.offsetInBytes, rgba.lengthInBytes),
      w,
      h,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    return completer.future;
  }

  /// Bake a 90° clockwise rotation into a new [ui.Image].
  static Future<ui.Image> rotateImageCw(ui.Image src) {
    return _rotateImage(src, quarterTurns: 1);
  }

  /// Bake a 90° counter-clockwise rotation into a new [ui.Image].
  static Future<ui.Image> rotateImageCcw(ui.Image src) {
    return _rotateImage(src, quarterTurns: 3);
  }

  static Future<ui.Image> _rotateImage(
    ui.Image src, {
    required int quarterTurns,
  }) async {
    final turns = quarterTurns % 4;
    final outW = turns.isOdd ? src.height : src.width;
    final outH = turns.isOdd ? src.width : src.height;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.translate(outW / 2, outH / 2);
    canvas.rotate(turns * math.pi / 2);
    canvas.drawImage(
      src,
      Offset(-src.width / 2, -src.height / 2),
      Paint()..filterQuality = FilterQuality.high,
    );
    final picture = recorder.endRecording();
    try {
      return await picture.toImage(outW, outH);
    } finally {
      picture.dispose();
    }
  }
}
