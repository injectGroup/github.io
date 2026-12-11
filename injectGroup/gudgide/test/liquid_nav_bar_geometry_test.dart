import 'package:flutter_test/flutter_test.dart';
// ignore: implementation_imports
import 'package:liquid_glass_easy/src/widgets/components/bottom_nav_bar/liquid_glass_nav_bar_layout.dart';

void main() {
  test('liquidGlassNavBarWidthForParent clamps then recovers', () {
    const desired = 358.0;
    expect(
      liquidGlassNavBarWidthForParent(
        desiredWidth: desired,
        parentWidth: 200,
      ),
      200,
    );
    expect(
      liquidGlassNavBarWidthForParent(
        desiredWidth: desired,
        parentWidth: 390,
      ),
      desired,
    );
    expect(
      liquidGlassNavBarWidthForParent(
        desiredWidth: desired,
        parentWidth: 0,
      ),
      desired,
    );
  });

  test('liquidGlassNavBarGeometryNeedsSync until OverlayPortal can align', () {
    expect(
      liquidGlassNavBarGeometryNeedsSync(
        geometryReady: false,
        currentLeft: 0,
        currentBottom: 0,
        currentWidth: 0,
        nextLeft: 16,
        nextBottom: 10,
        nextWidth: 358,
      ),
      isTrue,
    );
    expect(
      liquidGlassNavBarGeometryNeedsSync(
        geometryReady: true,
        currentLeft: 16,
        currentBottom: 10,
        currentWidth: 358,
        nextLeft: 16,
        nextBottom: 10,
        nextWidth: 358,
      ),
      isFalse,
    );
    expect(
      liquidGlassNavBarGeometryNeedsSync(
        geometryReady: true,
        currentLeft: 16,
        currentBottom: 10,
        currentWidth: 200,
        nextLeft: 16,
        nextBottom: 10,
        nextWidth: 358,
      ),
      isTrue,
    );
  });

  test('clamped layout keeps five equal cells inside the visible width', () {
    const full = LiquidGlassBottomNavBarLayout(
      itemCount: 5,
      width: 350,
      height: 64,
      padding: 6,
    );
    final clipped = full.copyWith(width: 140);
    expect(clipped.cellWidth, closeTo(25.6, 0.01));
    expect(full.cellWidth, closeTo(67.6, 0.01));
    // A ~2/5-width clip only has room for ~2 full-size cells — that is the
    // “glass shrunk to Chat + Discover” failure mode this clamp prevents.
    expect(clipped.width / full.cellWidth, closeTo(2.07, 0.05));
  });
}

