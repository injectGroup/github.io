import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/onboarding_conflicts.dart';

void main() {
  test('residenceVsGps flags UK GPS with Nigeria residence', () {
    final conflict = OnboardingConflicts.residenceVsGps(
      residenceIso: 'NG',
      gpsIso: 'GB',
      vpnAttestedClear: true,
    );
    expect(conflict, isNotNull);
    expect(conflict!.field, 'currentResidenceCountry');
    expect(conflict.chosenValue, 'NG');
    expect(conflict.summary, contains('GB'));
    expect(conflict.summary.toLowerCase(), contains('vpn'));
  });

  test('residenceVsGps ignores matching residence and GPS', () {
    expect(
      OnboardingConflicts.residenceVsGps(
        residenceIso: 'NG',
        gpsIso: 'NG',
        vpnAttestedClear: true,
      ),
      isNull,
    );
  });

  test('corridorVsGps flags guide market vs device location', () {
    final conflict = OnboardingConflicts.corridorVsGps(
      chosen: Corridor.nigeria,
      gpsCorridor: Corridor.uk,
      vpnAttestedClear: true,
    );
    expect(conflict, isNotNull);
    expect(conflict!.field, 'corridor');
  });

  test('corridorVsResidence flags living UK with NG guide market', () {
    final conflict = OnboardingConflicts.corridorVsResidence(
      chosen: Corridor.nigeria,
      residenceIso: 'GB',
    );
    expect(conflict, isNotNull);
    expect(conflict!.summary, contains('United Kingdom'));
  });

  test('travelPassportVsBritishCitizenship flags non-GB travel passport', () {
    final conflict = OnboardingConflicts.travelPassportVsBritishCitizenship(
      nationalities: const ['NG', 'GB'],
      travelPassportIsos: const ['NG'],
    );
    expect(conflict, isNotNull);
    expect(conflict!.field, 'travelPassportNationality');
    expect(conflict.summary, contains('2026'));
  });

  test('travelPassportVsBritishCitizenship accepts a set that includes GB', () {
    final conflict = OnboardingConflicts.travelPassportVsBritishCitizenship(
      nationalities: const ['NG', 'GB'],
      travelPassportIsos: const ['NG', 'GB'],
    );
    expect(conflict, isNull);
  });
}
