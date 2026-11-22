// Digital UK / Nigeria passport books for Workspace Documents → Travel.
// Why: Travel needs a full booklet (sample → uploaded pages), not only the
// Profile bio identity tile. See docs/design/digital-passports.md.

enum DigitalPassportNationality {
  gb,
  ng;

  String get iso => switch (this) {
        DigitalPassportNationality.gb => 'GB',
        DigitalPassportNationality.ng => 'NG',
      };

  String get sectionTitle => switch (this) {
        DigitalPassportNationality.gb => 'United Kingdom',
        DigitalPassportNationality.ng => 'Nigeria',
      };

  String get shortLabel => switch (this) {
        DigitalPassportNationality.gb => 'UK passport',
        DigitalPassportNationality.ng => 'Nigeria passport',
      };

  static DigitalPassportNationality? tryParse(String? raw) {
    final u = (raw ?? '').trim().toUpperCase();
    if (u == 'GB' || u == 'UK') return DigitalPassportNationality.gb;
    if (u == 'NG') return DigitalPassportNationality.ng;
    return null;
  }
}

enum DigitalPassportPageKind {
  cover,
  bio,
  observations,
  visa,
  other;

  static DigitalPassportPageKind parse(String? raw) {
    switch ((raw ?? '').trim().toLowerCase()) {
      case 'cover':
        return DigitalPassportPageKind.cover;
      case 'bio':
        return DigitalPassportPageKind.bio;
      case 'observations':
        return DigitalPassportPageKind.observations;
      case 'visa':
        return DigitalPassportPageKind.visa;
      default:
        return DigitalPassportPageKind.other;
    }
  }

  String get firestoreValue => name;
}

class DigitalPassportPage {
  const DigitalPassportPage({
    required this.index,
    required this.kind,
    required this.title,
    this.downloadUrl,
    this.storagePath,
    this.contentType,
    this.updatedAt,
  });

  final int index;
  final DigitalPassportPageKind kind;
  final String title;
  final String? downloadUrl;
  final String? storagePath;
  final String? contentType;
  final DateTime? updatedAt;

  bool get hasUpload {
    final u = downloadUrl?.trim() ?? '';
    return u.isNotEmpty;
  }

  /// Network (or https) image suitable for [Image.network].
  bool get hasNetworkImage {
    final u = downloadUrl?.trim() ?? '';
    return u.startsWith('https://') || u.startsWith('http://');
  }

  DigitalPassportPage copyWith({
    int? index,
    DigitalPassportPageKind? kind,
    String? title,
    String? downloadUrl,
    String? storagePath,
    String? contentType,
    DateTime? updatedAt,
    bool clearUpload = false,
  }) {
    return DigitalPassportPage(
      index: index ?? this.index,
      kind: kind ?? this.kind,
      title: title ?? this.title,
      downloadUrl: clearUpload ? null : (downloadUrl ?? this.downloadUrl),
      storagePath: clearUpload ? null : (storagePath ?? this.storagePath),
      contentType: clearUpload ? null : (contentType ?? this.contentType),
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'index': index,
        'kind': kind.firestoreValue,
        'title': title,
        if (downloadUrl != null) 'downloadUrl': downloadUrl,
        if (storagePath != null) 'storagePath': storagePath,
        if (contentType != null) 'contentType': contentType,
        if (updatedAt != null) 'updatedAt': updatedAt!.toUtc().toIso8601String(),
      };

  factory DigitalPassportPage.fromMap(Map<String, dynamic> data) {
    return DigitalPassportPage(
      index: (data['index'] as num?)?.toInt() ?? 0,
      kind: DigitalPassportPageKind.parse(data['kind'] as String?),
      title: (data['title'] as String?)?.trim().isNotEmpty == true
          ? (data['title'] as String).trim()
          : 'Page',
      downloadUrl: data['downloadUrl'] as String?,
      storagePath: data['storagePath'] as String?,
      contentType: data['contentType'] as String?,
      updatedAt: _parseIso(data['updatedAt']),
    );
  }
}

class DigitalPassportBook {
  const DigitalPassportBook({
    required this.id,
    required this.nationality,
    required this.pages,
    this.label = '',
    this.pageCount = DigitalPassportTemplates.defaultPageCount,
    this.createdAt,
    this.updatedAt,
    this.schemaVersion = 1,
  });

  final String id;
  final DigitalPassportNationality nationality;
  final String label;
  final int pageCount;
  final List<DigitalPassportPage> pages;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final int schemaVersion;

  int get uploadedPageCount => pages.where((p) => p.hasUpload).length;

  bool get isFullySample => uploadedPageCount == 0;

  String get displayTitle {
    final base = nationality.shortLabel;
    final t = label.trim();
    return t.isEmpty ? base : '$base · $t';
  }

  DigitalPassportPage? pageAt(int index) {
    for (final p in pages) {
      if (p.index == index) return p;
    }
    return null;
  }

  Map<String, dynamic> toFirestore() => {
        'nationality': nationality.iso,
        'label': label,
        'pageCount': pageCount,
        'pages': pages.map((p) => p.toMap()).toList(),
        'schemaVersion': schemaVersion,
        if (createdAt != null) 'createdAt': createdAt!.toUtc().toIso8601String(),
        'updatedAt': (updatedAt ?? DateTime.now().toUtc()).toIso8601String(),
      };

  factory DigitalPassportBook.fromFirestore(
    String id,
    Map<String, dynamic> data,
  ) {
    final nat = DigitalPassportNationality.tryParse(
          data['nationality'] as String?,
        ) ??
        DigitalPassportNationality.ng;
    final rawPages = data['pages'];
    final pages = <DigitalPassportPage>[];
    if (rawPages is List) {
      for (final item in rawPages) {
        if (item is Map) {
          pages.add(
            DigitalPassportPage.fromMap(Map<String, dynamic>.from(item)),
          );
        }
      }
    }
    pages.sort((a, b) => a.index.compareTo(b.index));
    final count = (data['pageCount'] as num?)?.toInt() ??
        (pages.isEmpty
            ? DigitalPassportTemplates.defaultPageCount
            : pages.length);
    return DigitalPassportBook(
      id: id,
      nationality: nat,
      label: (data['label'] as String?) ?? '',
      pageCount: count,
      pages: pages.isEmpty
          ? DigitalPassportTemplates.samplePages(nat, pageCount: count)
          : pages,
      createdAt: _parseIso(data['createdAt']),
      updatedAt: _parseIso(data['updatedAt']),
      schemaVersion: (data['schemaVersion'] as num?)?.toInt() ?? 1,
    );
  }

  DigitalPassportBook copyWith({
    String? label,
    List<DigitalPassportPage>? pages,
    DateTime? updatedAt,
  }) {
    return DigitalPassportBook(
      id: id,
      nationality: nationality,
      label: label ?? this.label,
      pageCount: pageCount,
      pages: pages ?? this.pages,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      schemaVersion: schemaVersion,
    );
  }
}

/// Framework sample layout for UK / Nigeria booklets (not a forgeable facsimile).
abstract final class DigitalPassportTemplates {
  static const defaultPageCount = 32;

  static List<DigitalPassportPage> samplePages(
    DigitalPassportNationality nationality, {
    int pageCount = defaultPageCount,
  }) {
    final n = pageCount.clamp(4, 64);
    final pages = <DigitalPassportPage>[
      const DigitalPassportPage(
        index: 0,
        kind: DigitalPassportPageKind.cover,
        title: 'Front cover',
      ),
      const DigitalPassportPage(
        index: 1,
        kind: DigitalPassportPageKind.observations,
        title: 'Inside cover',
      ),
      const DigitalPassportPage(
        index: 2,
        kind: DigitalPassportPageKind.bio,
        title: 'Bio data',
      ),
    ];
    for (var i = 3; i < n; i++) {
      pages.add(
        DigitalPassportPage(
          index: i,
          kind: DigitalPassportPageKind.visa,
          title: 'Page ${i + 1}',
        ),
      );
    }
    // Why: nationality is unused for slot structure but kept for call-site clarity.
    assert(nationality == DigitalPassportNationality.gb ||
        nationality == DigitalPassportNationality.ng);
    return pages;
  }

  static DigitalPassportBook newSampleBook({
    required String id,
    required DigitalPassportNationality nationality,
    String label = '',
    int pageCount = defaultPageCount,
  }) {
    final now = DateTime.now().toUtc();
    return DigitalPassportBook(
      id: id,
      nationality: nationality,
      label: label,
      pageCount: pageCount,
      pages: samplePages(nationality, pageCount: pageCount),
      createdAt: now,
      updatedAt: now,
    );
  }
}

DateTime? _parseIso(Object? raw) {
  if (raw == null) return null;
  if (raw is DateTime) return raw.toUtc();
  final s = '$raw'.trim();
  if (s.isEmpty) return null;
  return DateTime.tryParse(s)?.toUtc();
}
