import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/workspace/workspace_document_refine_math.dart';

void main() {
  group('DocumentRefineQuad', () {
    test('inset keeps corners inside the frame', () {
      final q = DocumentRefineQuad.inset(0.1);
      expect(q.tl, const Offset(0.1, 0.1));
      expect(q.tr, const Offset(0.9, 0.1));
      expect(q.br, const Offset(0.9, 0.9));
      expect(q.bl, const Offset(0.1, 0.9));
    });

    test('rotateCw cycles corners into upright positions', () {
      final q = DocumentRefineQuad.inset(0.1);
      final r = DocumentRefineMath.rotateCw(q);
      expect(r.tl.dx, closeTo(0.1, 1e-9));
      expect(r.tl.dy, closeTo(0.1, 1e-9));
      expect(r.tr.dx, closeTo(0.9, 1e-9));
      expect(r.tr.dy, closeTo(0.1, 1e-9));
    });

    test('rotateCcw undoes rotateCw', () {
      final q = DocumentRefineQuad.inset(0.12);
      final roundTrip = DocumentRefineMath.rotateCcw(
        DocumentRefineMath.rotateCw(q),
      );
      expect(roundTrip, q);
    });
  });

  group('DocumentRefineMath', () {
    test('clampCorner keeps a minimum gap', () {
      final q = DocumentRefineQuad.inset(0.05);
      final dragged = DocumentRefineMath.clampCorner(
        index: 0,
        raw: const Offset(0.95, 0.95),
        current: q,
      );
      expect(dragged.dx, lessThan(q.tr.dx));
      expect(dragged.dy, lessThan(q.bl.dy));
    });

    test('containRect letterboxes into the viewport', () {
      final fitted = DocumentRefineMath.containRect(
        const Size(200, 100),
        const Size(100, 100),
      );
      expect(fitted.width, 100);
      expect(fitted.height, 50);
      expect(fitted.top, 25);
    });

    test('displayToNorm and normToDisplay round-trip', () {
      const fitted = Rect.fromLTWH(10, 20, 200, 100);
      const norm = Offset(0.25, 0.5);
      final display = DocumentRefineMath.normToDisplay(norm, fitted);
      final back = DocumentRefineMath.displayToNorm(display, fitted);
      expect(back.dx, closeTo(0.25, 1e-9));
      expect(back.dy, closeTo(0.5, 1e-9));
    });

    test('hitTestCorner finds the nearest handle', () {
      final q = DocumentRefineQuad.inset(0);
      const fitted = Rect.fromLTWH(0, 0, 100, 100);
      final hit = DocumentRefineMath.hitTestCorner(
        local: const Offset(2, 2),
        quad: q,
        fitted: fitted,
      );
      expect(hit, 0);
    });

    test('outputSize averages edge lengths and caps long side', () {
      final q = DocumentRefineQuad.inset(0);
      final size = DocumentRefineMath.outputSize(
        q,
        const Size(4000, 2000),
      );
      expect(size.width, lessThanOrEqualTo(2400));
      expect(size.height, lessThanOrEqualTo(2400));
      expect(size.width / size.height, closeTo(2, 0.05));
    });

    test('colorMatrix is null only for original', () {
      expect(
        DocumentRefineMath.colorMatrix(DocumentRefineFilter.original),
        isNull,
      );
      expect(
        DocumentRefineMath.colorMatrix(DocumentRefineFilter.auto),
        hasLength(20),
      );
      expect(
        DocumentRefineMath.colorMatrix(DocumentRefineFilter.grayscale),
        hasLength(20),
      );
      expect(
        DocumentRefineMath.colorMatrix(DocumentRefineFilter.blackAndWhite),
        hasLength(20),
      );
    });
  });
}
