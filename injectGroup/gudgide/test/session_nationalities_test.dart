import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/session_state.dart';

void main() {
  test('nationalities can be shrunk and the travel passport cleared', () {
    final session = SessionState()
      ..updateStructuredProfile(
        nationalities: ['GB', 'NG'],
        travelPassportNationality: 'NG',
      );

    session.updateStructuredProfile(
      nationalities: ['GB'],
      clearTravelPassportNationality: true,
    );

    expect(session.nationalities, ['GB']);
    expect(session.travelPassportNationality, isNull);
  });

  test('clearing then setting travel passport keeps the new value', () {
    final session = SessionState()
      ..updateStructuredProfile(
        nationalities: ['GB', 'NG'],
        travelPassportNationality: 'NG',
      );

    session.updateStructuredProfile(
      nationalities: ['GB'],
      clearTravelPassportNationality: true,
      travelPassportNationality: 'GB',
    );

    expect(session.travelPassportNationality, 'GB');
  });

  test('several travel passports can be held, added and removed', () {
    final session = SessionState()
      ..updateStructuredProfile(
        nationalities: ['GB', 'NG', 'US'],
        travelPassports: ['NG', 'gb'],
      );

    expect(session.travelPassports, ['GB', 'NG']);
    expect(session.travelPassportNationality, 'GB');

    session.updateStructuredProfile(
      travelPassports: [...session.travelPassports, 'US'],
    );
    expect(session.travelPassports, ['GB', 'NG', 'US']);

    session.updateStructuredProfile(
      travelPassports: session.travelPassports.where((c) => c != 'GB').toList(),
    );
    expect(session.travelPassports, ['NG', 'US']);
    expect(session.travelPassportNationality, 'NG');
  });

  test(
    'adding a passport with its nationality works from an empty profile',
    () {
      final session = SessionState()
        ..updateStructuredProfile(
          nationalities: [...const <String>[], 'NG'],
          travelPassports: [...const <String>[], 'NG'],
        );

      session.updateStructuredProfile(
        nationalities: [...session.nationalities, 'GB'],
        travelPassports: [...session.travelPassports, 'GB'],
      );

      expect(session.nationalities, ['GB', 'NG']);
      expect(session.travelPassports, ['GB', 'NG']);
    },
  );

  test('travel passports must be held nationalities', () {
    final session = SessionState()
      ..updateStructuredProfile(
        nationalities: ['GB', 'NG'],
        travelPassports: ['GB', 'FR'],
      );
    expect(session.travelPassports, ['GB']);

    session.updateStructuredProfile(travelPassports: ['GB', 'NG']);
    session.updateStructuredProfile(nationalities: ['NG']);
    expect(session.travelPassports, ['NG']);
  });
}
