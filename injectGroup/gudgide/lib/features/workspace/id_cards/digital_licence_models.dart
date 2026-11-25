// Digital driving licence books for Workspace Documents.
// See docs/design/digital-id-cards.md.

import 'package:gudgide/features/workspace/id_cards/digital_id_card_models.dart';

class DigitalLicenceBook {
  const DigitalLicenceBook({
    required this.id,
    required this.country,
    required this.pages,
    this.label = '',
    this.pageCount = DigitalLicenceTemplates.pageCount,
    this.createdAt,
    this.updatedAt,
    this.schemaVersion = 1,
  });

  final String id;
  final DigitalIdCountry country;
  final String label;
  final int pageCount;
  final List<DigitalIdPage> pages;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final int schemaVersion;

  int get uploadedPageCount => pages.where((p) => p.hasUpload).length;

  bool get isFullySample => uploadedPageCount == 0;

  String get displayTitle {
    final base = country.iso == 'GB'
        ? 'UK driving licence'
        : '${country.countryName} driving licence';
    final t = label.trim();
    return t.isEmpty ? base : '$base · $t';
  }

  DigitalIdPage? pageAt(int index) {
    for (final p in pages) {
      if (p.index == index) return p;
    }
    return null;
  }

  Map<String, dynamic> toFirestore() => {
        'country': country.iso,
        'label': label,
        'pageCount': pageCount,
        'pages': pages.map((p) => p.toMap()).toList(),
        'schemaVersion': schemaVersion,
        if (createdAt != null)
          'createdAt': createdAt!.toUtc().toIso8601String(),
        'updatedAt': (updatedAt ?? DateTime.now().toUtc()).toIso8601String(),
      };

  factory DigitalLicenceBook.fromFirestore(
    String id,
    Map<String, dynamic> data,
  ) {
    final country = DigitalIdCountry.parseOrFallback(
      data['country'] as String?,
      fallback: DigitalIdCountry.gb,
    );
    final pages = parseDigitalIdPages(data['pages']);
    final resolved =
        pages.isEmpty ? DigitalLicenceTemplates.samplePages() : pages;
    return DigitalLicenceBook(
      id: id,
      country: country,
      label: (data['label'] as String?) ?? '',
      pageCount: resolved.length,
      pages: resolved,
      createdAt: parseDigitalIdIso(data['createdAt']),
      updatedAt: parseDigitalIdIso(data['updatedAt']),
      schemaVersion: (data['schemaVersion'] as num?)?.toInt() ?? 1,
    );
  }

  DigitalLicenceBook copyWith({
    String? label,
    List<DigitalIdPage>? pages,
    DateTime? updatedAt,
  }) {
    return DigitalLicenceBook(
      id: id,
      country: country,
      label: label ?? this.label,
      pageCount: pageCount,
      pages: pages ?? this.pages,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      schemaVersion: schemaVersion,
    );
  }
}

abstract final class DigitalLicenceTemplates {
  static const pageCount = 2;

  static List<DigitalIdPage> samplePages() => const [
        DigitalIdPage(
          index: 0,
          kind: DigitalIdPageKind.front,
          title: 'Front',
        ),
        DigitalIdPage(
          index: 1,
          kind: DigitalIdPageKind.back,
          title: 'Back',
        ),
      ];

  static DigitalLicenceBook newSampleBook({
    required String id,
    required DigitalIdCountry country,
    String label = '',
  }) {
    final now = DateTime.now().toUtc();
    return DigitalLicenceBook(
      id: id,
      country: country,
      label: label,
      pageCount: pageCount,
      pages: samplePages(),
      createdAt: now,
      updatedAt: now,
    );
  }
}
