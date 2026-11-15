import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/iso_countries.dart';
import 'package:gudgide/core/session_state.dart';

void main() {
  test('IsoCountries search matches name and code', () {
    final byName = IsoCountries.search('Nigeria');
    expect(byName.any((c) => c.code == 'NG'), isTrue);

    final byCode = IsoCountries.search('gb');
    expect(byCode.any((c) => c.code == 'GB'), isTrue);

    expect(IsoCountries.labelFor('NG'), 'Nigeria (NG)');
    expect(IsoCountries.byCode('ng')?.name, 'Nigeria');
  });

  test('SessionState stores explicit nationality and household', () {
    final s = SessionState();
    expect(s.needsPassportNationality, isFalse);

    s.restoreCompletedOnboarding();
    expect(s.needsPassportNationality, isTrue);

    s.updateStructuredProfile(
      nationalities: ['ng', 'gb'],
      travelPassportNationality: 'gb',
      currentResidenceCountry: 'ng',
      destinationCountry: kUkDestinationCountryCode,
      householdStatus: HouseholdStatus.solo,
      futureFamilySponsorship: FutureFamilySponsorship.yes,
    );
    expect(s.nationalities, ['GB', 'NG']);
    expect(s.travelPassportNationality, 'GB');
    expect(s.passportNationality, 'GB');
    expect(s.holdsBritishCitizenship, isTrue);
    expect(s.currentResidenceCountry, 'NG');
    expect(s.destinationCountry, 'GB');
    expect(s.householdStatus, HouseholdStatus.solo);
    expect(s.futureFamilySponsorship, FutureFamilySponsorship.yes);
    expect(s.needsPassportNationality, isFalse);

    s.updateStructuredProfile(
      householdStatus: HouseholdStatus.partner,
      clearFutureFamilySponsorship: true,
    );
    expect(s.householdStatus, HouseholdStatus.partner);
    expect(s.futureFamilySponsorship, isNull);
  });

  test('resetForSignedOut clears structured profile fields', () {
    final s = SessionState();
    s.updateStructuredProfile(
      nationalities: ['NG'],
      travelPassportNationality: 'NG',
      currentResidenceCountry: 'GB',
      destinationCountry: 'GB',
      householdStatus: HouseholdStatus.children,
    );
    s.resetForSignedOut();
    expect(s.nationalities, isEmpty);
    expect(s.travelPassportNationality, isNull);
    expect(s.passportNationality, isNull);
    expect(s.currentResidenceCountry, isNull);
    expect(s.destinationCountry, isNull);
    expect(s.householdStatus, isNull);
  });
}
