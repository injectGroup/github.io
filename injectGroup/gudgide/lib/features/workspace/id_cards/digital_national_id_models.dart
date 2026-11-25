// Digital national ID / NIN / NINO books for Workspace Documents.
// See docs/design/digital-id-cards.md.

import 'package:gudgide/features/workspace/id_cards/digital_id_card_models.dart';

enum DigitalNationalIdKind {
  ninSlip,
  nationalIdCard,
  ninoLetter;

  static DigitalNationalIdKind parse(String? raw) {
    switch ((raw ?? '').trim()) {
      case 'nationalIdCard':
        return DigitalNationalIdKind.nationalIdCard;
      case 'ninoLetter':
        return DigitalNationalIdKind.ninoLetter;
      default:
        return DigitalNationalIdKind.ninSlip;
    }
  }

  String get firestoreValue => name;

  String get label => switch (this) {
        DigitalNationalIdKind.ninSlip => 'NIN slip',
        DigitalNationalIdKind.nationalIdCard => 'National ID card',
        DigitalNationalIdKind.ninoLetter => 'NINO letter',
      };

  /// Default issuing country when the kind implies one.
  DigitalIdCountry get defaultCountry => switch (this) {
        DigitalNationalIdKind.ninSlip => DigitalIdCountry.ng,
        DigitalNationalIdKind.ninoLetter => DigitalIdCountry.gb,
        DigitalNationalIdKind.nationalIdCard => DigitalIdCountry.gb,
      };

  bool get needsCountryPicker =>
      this == DigitalNationalIdKind.nationalIdCard;

  int get pageCount =>
      this == DigitalNationalIdKind.ninoLetter ? 1 : 2;
}

class DigitalNationalIdBook {
  const DigitalNationalIdBook({
    required this.id,
    required this.kind,
    required this.country,
    required this.pages,
    this.label = '',
    this.pageCount = 2,
    this.createdAt,
    this.updatedAt,
    this.schemaVersion = 1,
  });

  final String id;
  final DigitalNationalIdKind kind;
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
    final kindLabel = kind.label;
    final countryBit = kind == DigitalNationalIdKind.ninoLetter
        ? 'UK'
        : country.iso == 'GB'
            ? 'UK'
            : country.countryName;
    final base = kind == DigitalNationalIdKind.ninSlip
        ? 'Nigeria NIN slip'
        : kind == DigitalNationalIdKind.ninoLetter
            ? 'UK NINO'
            : '$countryBit $kindLabel';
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
        'kind': kind.firestoreValue,
        'country': country.iso,
        'label': label,
        'pageCount': pageCount,
        'pages': pages.map((p) => p.toMap()).toList(),
        'schemaVersion': schemaVersion,
        if (createdAt != null)
          'createdAt': createdAt!.toUtc().toIso8601String(),
        'updatedAt': (updatedAt ?? DateTime.now().toUtc()).toIso8601String(),
      };

  factory DigitalNationalIdBook.fromFirestore(
    String id,
    Map<String, dynamic> data,
  ) {
    final kind = DigitalNationalIdKind.parse(data['kind'] as String?);
    final country = DigitalIdCountry.parseOrFallback(
      data['country'] as String?,
      fallback: kind.defaultCountry,
    );
    final pages = parseDigitalIdPages(data['pages']);
    final resolved = pages.isEmpty
        ? DigitalNationalIdTemplates.samplePages(kind)
        : pages;
    return DigitalNationalIdBook(
      id: id,
      kind: kind,
      country: country,
      label: (data['label'] as String?) ?? '',
      pageCount: resolved.length,
      pages: resolved,
      createdAt: parseDigitalIdIso(data['createdAt']),
      updatedAt: parseDigitalIdIso(data['updatedAt']),
      schemaVersion: (data['schemaVersion'] as num?)?.toInt() ?? 1,
    );
  }

  DigitalNationalIdBook copyWith({
    String? label,
    List<DigitalIdPage>? pages,
    DateTime? updatedAt,
  }) {
    return DigitalNationalIdBook(
      id: id,
      kind: kind,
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

abstract final class DigitalNationalIdTemplates {
  static List<DigitalIdPage> samplePages(DigitalNationalIdKind kind) {
    if (kind == DigitalNationalIdKind.ninoLetter) {
      return const [
        DigitalIdPage(
          index: 0,
          kind: DigitalIdPageKind.letter,
          title: 'NINO letter',
        ),
      ];
    }
    return const [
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
  }

  static DigitalNationalIdBook newSampleBook({
    required String id,
    required DigitalNationalIdKind kind,
    DigitalIdCountry? country,
    String label = '',
  }) {
    final now = DateTime.now().toUtc();
    final pages = samplePages(kind);
    return DigitalNationalIdBook(
      id: id,
      kind: kind,
      country: country ?? kind.defaultCountry,
      label: label,
      pageCount: pages.length,
      pages: pages,
      createdAt: now,
      updatedAt: now,
    );
  }
}
