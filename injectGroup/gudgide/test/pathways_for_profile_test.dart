import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/guide_options.dart';

void main() {
  group('pathwaysForProfile', () {
    test('GB destination keeps UK-only routes and britishCitizen when GB held',
        () {
      final pathways = pathwaysForProfile(
        nationalities: const ['NG', 'GB'],
        destinationCountry: 'GB',
      );
      expect(pathways.first, MigrationPathway.britishCitizen);
      expect(pathways, contains(MigrationPathway.ancestryYms));
      expect(pathways, contains(MigrationPathway.innovator));
      expect(pathways, contains(MigrationPathway.asylum));
      expect(pathways, isNot(contains(MigrationPathway.nigerianCitizen)));
    });

    test('NG destination hides UK-only routes and offers nigerianCitizen', () {
      final pathways = pathwaysForProfile(
        nationalities: const ['NG', 'GB'],
        destinationCountry: 'NG',
      );
      expect(pathways.first, MigrationPathway.nigerianCitizen);
      expect(pathways, contains(MigrationPathway.students));
      expect(pathways, contains(MigrationPathway.workers));
      expect(pathways, isNot(contains(MigrationPathway.britishCitizen)));
      expect(pathways, isNot(contains(MigrationPathway.ancestryYms)));
      expect(pathways, isNot(contains(MigrationPathway.innovator)));
      expect(pathways, isNot(contains(MigrationPathway.asylum)));
    });

    test('NG destination without NG nationality omits nigerianCitizen', () {
      final pathways = pathwaysForProfile(
        nationalities: const ['GB'],
        destinationCountry: 'NG',
      );
      expect(pathways, isNot(contains(MigrationPathway.nigerianCitizen)));
      expect(pathways, contains(MigrationPathway.workers));
    });
  });

  group('GuideOptions readiness destination-aware', () {
    test('NG workers readiness never mentions CAS or CoS', () {
      final options = GuideOptions.readinessFor(
        MigrationPathway.workers,
        destinationCountry: 'NG',
      );
      final joined = options.join(' ').toLowerCase();
      expect(joined, isNot(contains('cas')));
      expect(joined, isNot(contains('cos')));
      expect(joined, contains('nigeria'));
    });

    test('GB workers readiness still mentions CoS', () {
      final options = GuideOptions.readinessFor(
        MigrationPathway.workers,
        destinationCountry: 'GB',
      );
      expect(options.join(' '), contains('CoS'));
    });

    test('nigerianCitizen readiness is Nigeria-shaped', () {
      final options = GuideOptions.readinessFor(
        MigrationPathway.nigerianCitizen,
        destinationCountry: 'NG',
      );
      expect(options.join(' '), contains('Nigeria'));
      expect(options.join(' ').toLowerCase(), isNot(contains('cas')));
    });
  });

  test('labelForDestination marks NG student routes', () {
    expect(
      MigrationPathway.students.labelForDestination('NG'),
      contains('Nigeria'),
    );
    expect(
      MigrationPathway.students.labelForDestination('GB'),
      'Student',
    );
  });
}
