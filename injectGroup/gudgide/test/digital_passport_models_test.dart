import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/workspace/passport/digital_passport_models.dart';

void main() {
  group('DigitalPassportTemplates', () {
    test('sample pages include cover, bio, visas, and back cover', () {
      final pages = DigitalPassportTemplates.samplePages(
        DigitalPassportNationality.gb,
        pageCount: 8,
      );
      expect(pages.length, 8);
      expect(pages.first.kind, DigitalPassportPageKind.cover);
      expect(pages[2].kind, DigitalPassportPageKind.bio);
      expect(pages[3].kind, DigitalPassportPageKind.visa);
      expect(pages.last.kind, DigitalPassportPageKind.backCover);
      expect(pages.last.title, 'Back cover');
    });

    test('ensureBackCover upgrades last unuploaded visa slot', () {
      final pages = DigitalPassportTemplates.ensureBackCover([
        const DigitalPassportPage(
          index: 0,
          kind: DigitalPassportPageKind.cover,
          title: 'Front cover',
        ),
        const DigitalPassportPage(
          index: 1,
          kind: DigitalPassportPageKind.visa,
          title: 'Page 2',
        ),
      ]);
      expect(pages.last.kind, DigitalPassportPageKind.backCover);
      expect(pages.length, 2);
    });

    test('new sample book serialises nationality ISO', () {
      final book = DigitalPassportTemplates.newSampleBook(
        id: 'p1',
        nationality: DigitalPassportNationality.ng,
        label: 'Renewed',
      );
      final map = book.toFirestore();
      expect(map['nationality'], 'NG');
      expect(map['label'], 'Renewed');
      expect((map['pages'] as List).length, 32);
    });

    test('any-country sample book uses that ISO', () {
      final book = DigitalPassportTemplates.newSampleBook(
        id: 'p2',
        nationality: const DigitalPassportNationality('US'),
      );
      expect(book.toFirestore()['nationality'], 'US');
      expect(book.displayTitle, 'United States passport');
    });
  });

  group('DigitalPassportBook.fromFirestore', () {
    test('rebuilds GB book and uploaded count', () {
      final book = DigitalPassportBook.fromFirestore('id', {
        'nationality': 'GB',
        'label': '',
        'pageCount': 4,
        'pages': [
          {'index': 0, 'kind': 'cover', 'title': 'Front cover'},
          {
            'index': 2,
            'kind': 'bio',
            'title': 'Bio data',
            'downloadUrl': 'https://example.com/bio.jpg',
          },
        ],
        'schemaVersion': 1,
      });
      expect(book.nationality, DigitalPassportNationality.gb);
      expect(book.uploadedPageCount, 1);
      expect(book.pageAt(2)?.hasNetworkImage, isTrue);
      expect(book.displayTitle, 'UK passport');
    });

    test('loads non-corridor nationality', () {
      final book = DigitalPassportBook.fromFirestore('id', {
        'nationality': 'GH',
        'pages': const [],
        'schemaVersion': 1,
      });
      expect(book.nationality.iso, 'GH');
      expect(book.displayTitle, 'Ghana passport');
      expect(book.pages.last.kind, DigitalPassportPageKind.backCover);
    });

    test('upgrades legacy last visa to back cover on load', () {
      final book = DigitalPassportBook.fromFirestore('id', {
        'nationality': 'GB',
        'pages': [
          {'index': 0, 'kind': 'cover', 'title': 'Front cover'},
          {'index': 1, 'kind': 'visa', 'title': 'Page 2'},
        ],
        'schemaVersion': 1,
      });
      expect(book.pages.last.kind, DigitalPassportPageKind.backCover);
      expect(book.pages.last.title, 'Back cover');
    });
  });

  group('DigitalPassportNationality', () {
    test('parses GB UK NG and any alpha-2', () {
      expect(
        DigitalPassportNationality.tryParse('gb'),
        DigitalPassportNationality.gb,
      );
      expect(
        DigitalPassportNationality.tryParse('UK'),
        DigitalPassportNationality.gb,
      );
      expect(
        DigitalPassportNationality.tryParse('NG'),
        DigitalPassportNationality.ng,
      );
      expect(
        DigitalPassportNationality.tryParse('US'),
        const DigitalPassportNationality('US'),
      );
      expect(DigitalPassportNationality.tryParse('USA'), isNull);
      expect(DigitalPassportNationality.tryParse(''), isNull);
    });
  });
}
