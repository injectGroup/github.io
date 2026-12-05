import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/honour_badge_visual.dart';

void main() {
  group('honourBadgeVisual', () {
    test('stage medals use distinct shapes across the journey', () {
      final shapes = {
        for (var n = 1; n <= 7; n++)
          n: honourBadgeVisual('Stage $n complete').shape,
      };
      expect(shapes[1], HonourBadgeShape.hexagon);
      expect(shapes[2], HonourBadgeShape.diamond);
      expect(shapes[3], HonourBadgeShape.circle);
      expect(shapes[4], HonourBadgeShape.shield);
      expect(shapes[5], HonourBadgeShape.hexagon);
      expect(shapes[6], HonourBadgeShape.roundedSquare);
      expect(shapes[7], HonourBadgeShape.diamond);
      // Adjacent early stages are not the same silhouette.
      expect(shapes[1] == shapes[2], isFalse);
      expect(shapes[2] == shapes[3], isFalse);
      expect(shapes[3] == shapes[4], isFalse);
    });

    test('lifetime medals are distinct from each other', () {
      final trail = honourBadgeVisual('Trailblazer');
      final visa = honourBadgeVisual('Visa Veteran');
      final ninety = honourBadgeVisual('First 90 Days');
      final year = honourBadgeVisual('1 Year on Journey');

      expect(trail.shape, HonourBadgeShape.hexagon);
      expect(trail.brandIcon, GudgideBrandIcon.macroLaunchpad);
      expect(visa.shape, HonourBadgeShape.shield);
      expect(ninety.shape, HonourBadgeShape.roundedSquare);
      expect(year.shape, HonourBadgeShape.circle);
      expect(year.motif, HonourBadgeMotif.trophy);

      expect(
        {trail.shape, visa.shape, ninety.shape, year.shape}.length,
        greaterThanOrEqualTo(3),
      );
    });

    test('reputation catalog badges have kits', () {
      final housing = honourBadgeVisual('housing_sage');
      final nmc = honourBadgeVisual('nmc_exam_guide');
      final top5 = honourBadgeVisual('top_5_contributor');
      final top1 = honourBadgeVisual('top_1_contributor');

      expect(housing.shape, HonourBadgeShape.hexagon);
      expect(housing.motif, HonourBadgeMotif.house);
      expect(nmc.shape, HonourBadgeShape.diamond);
      expect(top5.motif, HonourBadgeMotif.percent);
      expect(top1.motif, HonourBadgeMotif.sparkle);
    });

    test('unknown ids fall back to circle medal kit', () {
      final unknown = honourBadgeVisual('Some Future Medal');
      expect(unknown.shape, HonourBadgeShape.circle);
      expect(unknown.brandIcon, GudgideBrandIcon.badgeMedal);
    });
  });
}
