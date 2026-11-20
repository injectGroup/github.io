import 'package:gudgide/core/constants.dart';

/// Detected mismatch between a structured onboarding answer and other signals.
class OnboardingConflict {
  const OnboardingConflict({
    required this.field,
    required this.chosenValue,
    required this.chosenLabel,
    required this.summary,
  });

  /// Stable field id (`currentResidenceCountry`, `corridor`, …).
  final String field;
  final String chosenValue;
  final String chosenLabel;

  /// Plain-language conflict for the AI + UI.
  final String summary;
}

/// Pure conflict rules for onboarding (GPS vs declarations, corridor vs GPS).
class OnboardingConflicts {
  OnboardingConflicts._();

  /// Map ISO alpha-2 to our GPS corridor codes when we can.
  static String? isoFromCorridor(Corridor? corridor) {
    return switch (corridor) {
      Corridor.nigeria => 'NG',
      Corridor.uk => 'GB',
      null => null,
    };
  }

  static Corridor? corridorFromIso(String? iso) {
    switch (iso?.trim().toUpperCase()) {
      case 'NG':
        return Corridor.nigeria;
      case 'GB':
        return Corridor.uk;
      default:
        return null;
    }
  }

  /// Residence country disagrees with GPS-inferred NG/GB box.
  static OnboardingConflict? residenceVsGps({
    required String residenceIso,
    required String? gpsIso,
    required bool vpnAttestedClear,
  }) {
    final chosen = residenceIso.trim().toUpperCase();
    final gps = gpsIso?.trim().toUpperCase();
    if (gps == null || gps.isEmpty || chosen == gps) return null;
    final vpnNote = vpnAttestedClear
        ? 'They already attested they are not using a VPN.'
        : 'VPN status is unclear.';
    return OnboardingConflict(
      field: 'currentResidenceCountry',
      chosenValue: chosen,
      chosenLabel: chosen,
      summary:
          'Device location suggests $gps, but they selected residence $chosen. '
          '$vpnNote Possible holiday travel, mistap, helping someone else, '
          'or a network that looks like another country — ask them to explain '
          'or confirm which is correct.',
    );
  }

  /// Guide-market corridor disagrees with GPS-inferred corridor.
  static OnboardingConflict? corridorVsGps({
    required Corridor chosen,
    required Corridor? gpsCorridor,
    required bool vpnAttestedClear,
  }) {
    if (gpsCorridor == null || chosen == gpsCorridor) return null;
    final chosenLabel =
        chosen == Corridor.uk ? 'United Kingdom' : 'Nigeria';
    final gpsLabel =
        gpsCorridor == Corridor.uk ? 'United Kingdom' : 'Nigeria';
    final vpnNote = vpnAttestedClear
        ? 'They already attested they are not using a VPN.'
        : 'VPN status is unclear.';
    return OnboardingConflict(
      field: 'corridor',
      chosenValue: chosen.name,
      chosenLabel: chosenLabel,
      summary:
          'Device location suggests $gpsLabel, but they chose guide market '
          '$chosenLabel. $vpnNote Ask whether they mistapped, are visiting, '
          'or want content/payments for the other market while physically elsewhere.',
    );
  }

  /// Holds British citizenship but chose travel passports without a British one.
  ///
  /// [OnboardingConflict.chosenValue] is the chosen codes joined with commas.
  static OnboardingConflict? travelPassportVsBritishCitizenship({
    required Iterable<String> nationalities,
    required Iterable<String> travelPassportIsos,
  }) {
    final codes =
        nationalities.map((c) => c.trim().toUpperCase()).toSet();
    final travel = travelPassportIsos.map((c) => c.trim().toUpperCase()).toList();
    if (travel.isEmpty || !codes.contains('GB') || travel.contains('GB')) {
      return null;
    }
    final travelLabel = travel.join(', ');
    return OnboardingConflict(
      field: 'travelPassportNationality',
      chosenValue: travel.join(','),
      chosenLabel: travelLabel,
      summary:
          'They hold British citizenship (GB) but chose travel passport(s) $travelLabel. '
          'From February 2026 UK border rules, British dual nationals must '
          'travel on a valid British passport or Certificate of Entitlement — '
          'not another passport alone. Ask them to confirm they will travel on '
          'a British passport, renew one, or change the travel-passport choice.',
    );
  }

  /// Guide market disagrees with declared residence when both map to NG/UK.
  static OnboardingConflict? corridorVsResidence({
    required Corridor chosen,
    required String? residenceIso,
  }) {
    final residenceCorridor = corridorFromIso(residenceIso);
    if (residenceCorridor == null || chosen == residenceCorridor) return null;
    final chosenLabel =
        chosen == Corridor.uk ? 'United Kingdom' : 'Nigeria';
    final residenceLabel =
        residenceCorridor == Corridor.uk ? 'United Kingdom' : 'Nigeria';
    return OnboardingConflict(
      field: 'corridor',
      chosenValue: chosen.name,
      chosenLabel: chosenLabel,
      summary:
          'They said they live in $residenceLabel but chose guide market '
          '$chosenLabel. Ask whether that is intentional (e.g. helping someone '
          'else, dual context) or a mistap.',
    );
  }
}
