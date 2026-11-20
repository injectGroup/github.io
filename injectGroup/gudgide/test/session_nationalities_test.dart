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
}
