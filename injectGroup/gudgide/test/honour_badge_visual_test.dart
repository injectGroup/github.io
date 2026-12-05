import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/honour_badge_visual.dart';

void main() {
  group('honourBadgeVisual Niche A', () {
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
      expect(shapes[1] == shapes[2], isFalse);
      expect(shapes[2] == shapes[3], isFalse);
      expect(shapes[3] == shapes[4], isFalse);
    });

    test('approved relocation motifs — no Stage 3 / VV plane collision', () {
      expect(
        honourBadgeVisual('Stage 1 complete').brandIcon,
        GudgideBrandIcon.phasePrepare,
      );
      expect(
        honourBadgeVisual('Stage 2 complete').brandIcon,
        GudgideBrandIcon.badgeCertificate,
      );
      expect(
        honourBadgeVisual('Stage 3 complete').brandIcon,
        GudgideBrandIcon.phaseTravel,
      );
      expect(
        honourBadgeVisual('Visa Veteran').brandIcon,
        GudgideBrandIcon.badgePassport,
      );
      expect(
        honourBadgeVisual('Stage 4 complete').brandIcon,
        GudgideBrandIcon.phaseSettle,
      );
      expect(
        honourBadgeVisual('First 90 Days').brandIcon,
        GudgideBrandIcon.badgeCalendar90,
      );
      expect(
        honourBadgeVisual('Stage 6 complete').brandIcon,
        GudgideBrandIcon.badgeFamily,
      );
      expect(
        honourBadgeVisual('Stage 7 complete').brandIcon,
        GudgideBrandIcon.badgeWealthGrowth,
      );
      expect(
        honourBadgeVisual('1 Year on Journey').brandIcon,
        GudgideBrandIcon.badgeSapling,
      );
      expect(
        honourBadgeVisual('Trailblazer').brandIcon,
        GudgideBrandIcon.macroLaunchpad,
      );
    });

    test('Journey shelf brand icons are unique', () {
      final ids = <String>[
        for (var n = 1; n <= 7; n++) 'Stage $n complete',
        'Trailblazer',
        'Visa Veteran',
        'First 90 Days',
        '1 Year on Journey',
      ];
      final icons = ids.map((id) => honourBadgeVisual(id).brandIcon).toList();
      expect(icons.every((i) => i != null), isTrue);
      expect(icons.toSet().length, icons.length);
    });

    test('reputation kits stay distinct from stage house / suitcase', () {
      expect(
        honourBadgeVisual('housing_sage').brandIcon,
        GudgideBrandIcon.badgeHousingKey,
      );
      expect(
        honourBadgeVisual('nmc_exam_guide').brandIcon,
        GudgideBrandIcon.badgeExam,
      );
      expect(
        honourBadgeVisual('housing_sage').brandIcon,
        isNot(GudgideBrandIcon.phaseSettle),
      );
      expect(
        honourBadgeVisual('nmc_exam_guide').brandIcon,
        isNot(GudgideBrandIcon.phasePrepare),
      );
    });

    test('unknown ids fall back to circle medal kit', () {
      final unknown = honourBadgeVisual('Some Future Medal');
      expect(unknown.shape, HonourBadgeShape.circle);
      expect(unknown.brandIcon, GudgideBrandIcon.badgeMedal);
    });
  });
}
