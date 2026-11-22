import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/workspace/passport/digital_passport_models.dart';
import 'package:gudgide/features/workspace/passport/digital_passport_strip.dart';

void main() {
  group('DigitalPassportTemplates', () {
    test('sample pages include cover, bio, and visa slots', () {
      final pages = DigitalPassportTemplates.samplePages(
        DigitalPassportNationality.gb,
        pageCount: 8,
      );
      expect(pages.length, 8);
      expect(pages.first.kind, DigitalPassportPageKind.cover);
      expect(pages[2].kind, DigitalPassportPageKind.bio);
      expect(pages.last.kind, DigitalPassportPageKind.visa);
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
  });

  group('DigitalPassportNationality', () {
    test('parses GB UK NG', () {
      expect(DigitalPassportNationality.tryParse('gb'), DigitalPassportNationality.gb);
      expect(DigitalPassportNationality.tryParse('UK'), DigitalPassportNationality.gb);
      expect(DigitalPassportNationality.tryParse('NG'), DigitalPassportNationality.ng);
      expect(DigitalPassportNationality.tryParse('US'), isNull);
    });
  });

  group('DigitalPassportStrip.nationalitiesForTravelPassports', () {
    test('keeps only GB/NG in travel order and dedupes', () {
      expect(
        DigitalPassportStrip.nationalitiesForTravelPassports(['NG', 'US', 'GB', 'ng']),
        [
          DigitalPassportNationality.ng,
          DigitalPassportNationality.gb,
        ],
      );
      expect(
        DigitalPassportStrip.nationalitiesForTravelPassports(const []),
        isEmpty,
      );
    });
  });
}
