import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/workspace/id_cards/digital_id_card_models.dart';
import 'package:gudgide/features/workspace/id_cards/digital_licence_models.dart';
import 'package:gudgide/features/workspace/id_cards/digital_national_id_models.dart';

void main() {
  group('DigitalLicenceTemplates', () {
    test('sample has front and back only', () {
      final pages = DigitalLicenceTemplates.samplePages();
      expect(pages.length, 2);
      expect(pages.first.kind, DigitalIdPageKind.front);
      expect(pages.last.kind, DigitalIdPageKind.back);
    });

    test('new sample book serialises country ISO', () {
      final book = DigitalLicenceTemplates.newSampleBook(
        id: 'l1',
        country: const DigitalIdCountry('US'),
        label: 'Renewed',
      );
      final map = book.toFirestore();
      expect(map['country'], 'US');
      expect(map['label'], 'Renewed');
      expect((map['pages'] as List).length, 2);
      expect(book.displayTitle, 'United States driving licence · Renewed');
    });

    test('UK display title uses short label', () {
      final book = DigitalLicenceTemplates.newSampleBook(
        id: 'l2',
        country: DigitalIdCountry.gb,
      );
      expect(book.displayTitle, 'UK driving licence');
    });
  });

  group('DigitalLicenceBook.fromFirestore', () {
    test('rebuilds uploaded count', () {
      final book = DigitalLicenceBook.fromFirestore('id', {
        'country': 'NG',
        'pages': [
          {'index': 0, 'kind': 'front', 'title': 'Front'},
          {
            'index': 1,
            'kind': 'back',
            'title': 'Back',
            'downloadUrl': 'https://example.com/back.jpg',
          },
        ],
        'schemaVersion': 1,
      });
      expect(book.country, DigitalIdCountry.ng);
      expect(book.uploadedPageCount, 1);
      expect(book.pageAt(1)?.hasNetworkImage, isTrue);
    });

    test('empty pages get sample front/back', () {
      final book = DigitalLicenceBook.fromFirestore('id', {
        'country': 'GH',
        'pages': const [],
        'schemaVersion': 1,
      });
      expect(book.pages.length, 2);
      expect(book.country.iso, 'GH');
    });
  });

  group('DigitalNationalIdTemplates', () {
    test('NIN slip defaults to NG with 2 pages', () {
      final book = DigitalNationalIdTemplates.newSampleBook(
        id: 'n1',
        kind: DigitalNationalIdKind.ninSlip,
      );
      expect(book.country, DigitalIdCountry.ng);
      expect(book.pages.length, 2);
      expect(book.displayTitle, 'Nigeria NIN slip');
    });

    test('NINO letter defaults to GB with 1 page', () {
      final book = DigitalNationalIdTemplates.newSampleBook(
        id: 'n2',
        kind: DigitalNationalIdKind.ninoLetter,
      );
      expect(book.country, DigitalIdCountry.gb);
      expect(book.pages.length, 1);
      expect(book.pages.first.kind, DigitalIdPageKind.letter);
      expect(book.displayTitle, 'UK NINO');
    });

    test('national ID card uses chosen country', () {
      final book = DigitalNationalIdTemplates.newSampleBook(
        id: 'n3',
        kind: DigitalNationalIdKind.nationalIdCard,
        country: const DigitalIdCountry('GH'),
      );
      expect(book.country.iso, 'GH');
      expect(book.pages.length, 2);
      expect(book.displayTitle, 'Ghana National ID card');
    });
  });

  group('DigitalNationalIdBook.fromFirestore', () {
    test('parses kind and fills sample when pages empty', () {
      final book = DigitalNationalIdBook.fromFirestore('id', {
        'kind': 'ninoLetter',
        'country': 'GB',
        'pages': const [],
        'schemaVersion': 1,
      });
      expect(book.kind, DigitalNationalIdKind.ninoLetter);
      expect(book.pages.length, 1);
    });
  });

  group('DigitalIdCountry', () {
    test('UK maps to GB', () {
      expect(DigitalIdCountry.tryParse('uk')?.iso, 'GB');
    });
  });
}
