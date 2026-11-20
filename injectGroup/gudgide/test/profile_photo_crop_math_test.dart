import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/widgets/profile_photo_cropper_screen.dart';

void main() {
  const crop = 300.0;
  const landscape = Size(2000, 1000);

  group('ProfilePhotoCropMath.displaySize', () {
    test('short side fills the crop window at zoom 1', () {
      final size = ProfilePhotoCropMath.displaySize(landscape, crop, 1);
      expect(size.height, crop);
      expect(size.width, 600);
    });

    test('zoom scales both sides', () {
      final size = ProfilePhotoCropMath.displaySize(landscape, crop, 2);
      expect(size, const Size(1200, 600));
    });
  });

  group('ProfilePhotoCropMath.clampOffset', () {
    test('cannot pan along the short side at zoom 1', () {
      final display = ProfilePhotoCropMath.displaySize(landscape, crop, 1);
      final clamped = ProfilePhotoCropMath.clampOffset(
        const Offset(500, 80),
        display,
        crop,
      );
      expect(clamped, const Offset(150, 0));
    });

    test('keeps the image covering the crop window when zoomed', () {
      final display = ProfilePhotoCropMath.displaySize(landscape, crop, 2);
      final clamped = ProfilePhotoCropMath.clampOffset(
        const Offset(-9999, 9999),
        display,
        crop,
      );
      expect(clamped, const Offset(-450, 150));
    });
  });

  group('ProfilePhotoCropMath.sourceRect', () {
    test('centred landscape photo crops the middle square', () {
      final rect = ProfilePhotoCropMath.sourceRect(
        image: landscape,
        cropSide: crop,
        zoom: 1,
        offset: Offset.zero,
      );
      expect(rect, const Rect.fromLTWH(500, 0, 1000, 1000));
    });

    test('panning the image right reveals the left of the photo', () {
      final rect = ProfilePhotoCropMath.sourceRect(
        image: landscape,
        cropSide: crop,
        zoom: 1,
        offset: const Offset(150, 0),
      );
      expect(rect, const Rect.fromLTWH(0, 0, 1000, 1000));
    });

    test('zoom 2 halves the visible source region', () {
      final rect = ProfilePhotoCropMath.sourceRect(
        image: landscape,
        cropSide: crop,
        zoom: 2,
        offset: Offset.zero,
      );
      expect(rect, const Rect.fromLTWH(750, 250, 500, 500));
    });
  });
}
