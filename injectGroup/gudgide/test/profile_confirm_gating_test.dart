import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/phone_dial.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/user_profile.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/services/places_client.dart';
import 'package:gudgide/widgets/address_finder_screen.dart';
import 'package:gudgide/widgets/phone_edit_screen.dart';

/// Records writes instead of touching Firestore. Only [persistProfile] is used
/// by the screens under test.
class _RecordingAuth implements AuthService {
  final List<List<String>> stamps = [];

  @override
  Future<void> persistProfile(
    SessionState session, {
    Iterable<String> stampFields = const [],
  }) async {
    stamps.add(stampFields.toList());
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakePlaces implements PlacesClient {
  @override
  Future<PlacesAutocompleteResult> autocomplete({
    required String input,
    required String country,
  }) async {
    return const PlacesAutocompleteResult(
      source: 'google',
      predictions: [
        PlacePrediction(
          placeId: 'p1',
          primaryText: '10 Downing Street',
          secondaryText: 'London',
          fullText: '10 Downing Street, London',
          parts: PlaceAddressParts(
            houseNumber: '10',
            street: 'Downing Street',
            city: 'London',
            postalCode: 'SW1A 2AA',
          ),
        ),
      ],
    );
  }

  @override
  Future<PlaceAddressParts?> placeDetails({required String placeId}) async =>
      null;

  @override
  Future<PlaceAddressParts?> reverseGeocode({
    required double latitude,
    required double longitude,
    required String country,
  }) async =>
      null;
}

FilledButton _button(WidgetTester tester) =>
    tester.widget<FilledButton>(find.byType(FilledButton));

Future<void> _settleConfirm(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
}

void main() {
  group('PhoneEditScreen', () {
    testWidgets('Confirm grays out after confirming until a digit is edited',
        (tester) async {
      final auth = _RecordingAuth();
      final session = SessionState();
      await tester.pumpWidget(
        MaterialApp(
          home: PhoneEditScreen(
            session: session,
            dial: PhoneDialCode.uk,
            auth: auth,
          ),
        ),
      );

      expect(_button(tester).onPressed, isNull);

      const digits = '7123456789';
      for (var i = 0; i < digits.length; i++) {
        await tester.enterText(find.byType(TextField).at(i), digits[i]);
        await tester.pump();
      }
      expect(_button(tester).onPressed, isNotNull);

      await tester.tap(find.byType(FilledButton));
      await _settleConfirm(tester);

      expect(auth.stamps, [
        [ProfileField.phoneUk],
      ]);
      expect(_button(tester).onPressed, isNull);
      expect(find.text('Confirmed'), findsOneWidget);

      await tester.enterText(find.byType(TextField).at(9), '0');
      await tester.pump();
      expect(_button(tester).onPressed, isNotNull);
      expect(find.text('Confirm'), findsOneWidget);
    });

    testWidgets('a UK number that does not start with 7 cannot be confirmed',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: PhoneEditScreen(
            session: SessionState(),
            dial: PhoneDialCode.uk,
            auth: _RecordingAuth(),
          ),
        ),
      );

      const digits = '1123456789';
      for (var i = 0; i < digits.length; i++) {
        await tester.enterText(find.byType(TextField).at(i), digits[i]);
        await tester.pump();
      }

      expect(find.text('UK mobile numbers start with 7'), findsOneWidget);
      expect(_button(tester).onPressed, isNull);
    });
  });

  group('AddressFinderScreen', () {
    Future<void> pumpScreen(
      WidgetTester tester,
      _RecordingAuth auth,
    ) async {
      tester.view.physicalSize = const Size(900, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: AddressFinderScreen(
            session: SessionState(),
            auth: auth,
            places: _FakePlaces(),
            lockedCountry: AddressCountry.uk,
          ),
        ),
      );
    }

    Future<void> pickSuggestion(WidgetTester tester) async {
      await tester.enterText(find.byType(TextField).first, 'Downing');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      await tester.tap(find.text('10 Downing Street'));
      await tester.pumpAndSettle();
    }

    testWidgets('a picked suggestion fills the fields and shows its chip',
        (tester) async {
      await pumpScreen(tester, _RecordingAuth());
      await pickSuggestion(tester);

      expect(find.byType(Chip), findsOneWidget);
      expect(_button(tester).onPressed, isNotNull);
    });

    testWidgets('editing an autofilled field unselects the suggestion chip',
        (tester) async {
      await pumpScreen(tester, _RecordingAuth());
      await pickSuggestion(tester);
      expect(find.byType(Chip), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('address-street')),
        'Downing Street West',
      );
      await tester.pump();

      expect(find.byType(Chip), findsNothing);
      // Regression: dropping the chip must not rebuild the field being typed in.
      expect(
        tester.state<EditableTextState>(
          find.descendant(
            of: find.byKey(const Key('address-street')),
            matching: find.byType(EditableText),
          ),
        ).widget.focusNode.hasFocus,
        isTrue,
      );
    });

    testWidgets('Save grays out after saving until the address is edited',
        (tester) async {
      final auth = _RecordingAuth();
      await pumpScreen(tester, auth);
      await pickSuggestion(tester);

      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      expect(auth.stamps, [
        [ProfileField.addressUk],
      ]);
      expect(_button(tester).onPressed, isNull);
      expect(find.text('Saved'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('address-house')), '11');
      await tester.pump();
      expect(_button(tester).onPressed, isNotNull);
      expect(find.text('Save'), findsOneWidget);
    });

    testWidgets('an invalid postcode keeps Save gray and explains why',
        (tester) async {
      await pumpScreen(tester, _RecordingAuth());
      await pickSuggestion(tester);

      await tester.enterText(find.byKey(const Key('address-postal')), 'nope');
      await tester.pump();
      // Errors appear once the user leaves the field, not mid-typing.
      await tester.tap(find.byKey(const Key('address-city')));
      await tester.pump();

      expect(_button(tester).onPressed, isNull);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('address-postal')))
            .decoration!
            .errorText,
        contains('valid UK postcode'),
      );
    });
  });
}
