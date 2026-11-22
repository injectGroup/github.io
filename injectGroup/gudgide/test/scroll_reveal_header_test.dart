import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/widgets/scroll_reveal_header.dart';

void main() {
  group('ScrollRevealHeaderPolicy', () {
    test('stays hidden while the in-flow header is still on screen', () {
      final policy = ScrollRevealHeaderPolicy(headerExtent: 64);
      expect(
        policy.handleScrollUpdate(pixels: 20, scrollDelta: 10),
        isFalse,
      );
      expect(policy.overlayVisible, isFalse);
    });

    test('shows overlay when scrolling up after the header left the viewport', () {
      final policy = ScrollRevealHeaderPolicy(headerExtent: 64);
      expect(
        policy.handleScrollUpdate(pixels: 120, scrollDelta: 40),
        isFalse,
      );
      expect(policy.overlayVisible, isFalse);

      expect(
        policy.handleScrollUpdate(pixels: 100, scrollDelta: -20),
        isTrue,
      );
      expect(policy.overlayVisible, isTrue);
    });

    test('hides overlay when scrolling down again', () {
      final policy = ScrollRevealHeaderPolicy(headerExtent: 64)
        ..overlayVisible = true;

      expect(
        policy.handleScrollUpdate(pixels: 140, scrollDelta: 24),
        isTrue,
      );
      expect(policy.overlayVisible, isFalse);
    });

    test('hides overlay when the in-flow header returns', () {
      final policy = ScrollRevealHeaderPolicy(headerExtent: 64)
        ..overlayVisible = true;

      expect(
        policy.handleScrollUpdate(pixels: 10, scrollDelta: -30),
        isTrue,
      );
      expect(policy.overlayVisible, isFalse);
    });

    test('ignores tiny scroll deltas to avoid flicker', () {
      final policy = ScrollRevealHeaderPolicy(headerExtent: 64);
      expect(
        policy.handleScrollUpdate(pixels: 120, scrollDelta: -1),
        isFalse,
      );
      expect(policy.overlayVisible, isFalse);
    });
  });
}
