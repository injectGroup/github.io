import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/directory_geo.dart';
import 'package:gudgide/core/discover_taxonomy.dart';
import 'package:gudgide/services/directory_service.dart';

void main() {
  test('milesBetween is ~0 for same point', () {
    expect(
      milesBetween(lat1: 51.5, lng1: -0.12, lat2: 51.5, lng2: -0.12),
      closeTo(0, 0.01),
    );
  });

  test('milesBetween London to Birmingham is in a sensible range', () {
    final m = milesBetween(
      lat1: 51.5074,
      lng1: -0.1278,
      lat2: 52.4797,
      lng2: -1.9026,
    );
    expect(m, greaterThan(90));
    expect(m, lessThan(130));
  });

  test('filterNearMe respects radius and category', () {
    final all = DirectoryService.ukFallback;
    final near = DirectoryService.filterNearMe(
      all: all,
      categoryId: DiscoverNearMeCategory.faith,
      anchorLat: 51.52,
      anchorLng: -0.1246,
      radius: DiscoverRadius.mi10,
    );
    expect(near, isNotEmpty);
    expect(
      near.every((l) => l.categoryNormalized == DiscoverNearMeCategory.faith),
      isTrue,
    );
  });

  test('filterEssentials returns essentials layer only', () {
    final essentials = DirectoryService.filterEssentials(
      DirectoryService.ukFallback,
    );
    expect(essentials, isNotEmpty);
    expect(essentials.every((l) => l.isEssentials), isTrue);
  });

  test('DiscoverNearMeCategory.normalize maps legacy categories', () {
    expect(
      DiscoverNearMeCategory.normalize('Religious'),
      DiscoverNearMeCategory.faith,
    );
    expect(
      DiscoverNearMeCategory.normalize('Shops'),
      DiscoverNearMeCategory.food,
    );
  });
}
