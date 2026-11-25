// Shared models for digital driving licences and national ID cards.
// Why: card-shaped front/back (or single NINO letter) — not passport booklets.
// See docs/design/digital-id-cards.md.

import 'package:gudgide/core/iso_countries.dart';

/// Issuing country for a digital ID card (any ISO 3166-1 alpha-2).
class DigitalIdCountry {
  const DigitalIdCountry(this.iso);

  /// Uppercase ISO 3166-1 alpha-2 (e.g. `GB`, `NG`, `US`).
  final String iso;

  static const gb = DigitalIdCountry('GB');
  static const ng = DigitalIdCountry('NG');

  String get countryName {
    final known = IsoCountries.byCode(iso);
    if (known != null) return known.name;
    return iso;
  }

  /// Parses any alpha-2 (and `UK` → `GB`). Returns null if empty / invalid.
  static DigitalIdCountry? tryParse(String? raw) {
    var u = (raw ?? '').trim().toUpperCase();
    if (u.isEmpty) return null;
    if (u == 'UK') u = 'GB';
    if (u.length != 2) return null;
    if (!_alpha2.hasMatch(u)) return null;
    return DigitalIdCountry(u);
  }

  static DigitalIdCountry parseOrFallback(
    String? raw, {
    DigitalIdCountry fallback = DigitalIdCountry.gb,
  }) {
    return tryParse(raw) ?? fallback;
  }

  static final _alpha2 = RegExp(r'^[A-Z]{2}$');

  @override
  bool operator ==(Object other) =>
      other is DigitalIdCountry && other.iso == iso;

  @override
  int get hashCode => iso.hashCode;

  @override
  String toString() => 'DigitalIdCountry($iso)';
}

enum DigitalIdPageKind {
  front,
  back,
  letter;

  static DigitalIdPageKind parse(String? raw) {
    switch ((raw ?? '').trim().toLowerCase()) {
      case 'back':
        return DigitalIdPageKind.back;
      case 'letter':
        return DigitalIdPageKind.letter;
      default:
        return DigitalIdPageKind.front;
    }
  }

  String get firestoreValue => name;
}

class DigitalIdPage {
  const DigitalIdPage({
    required this.index,
    required this.kind,
    required this.title,
    this.downloadUrl,
    this.storagePath,
    this.contentType,
    this.updatedAt,
  });

  final int index;
  final DigitalIdPageKind kind;
  final String title;
  final String? downloadUrl;
  final String? storagePath;
  final String? contentType;
  final DateTime? updatedAt;

  bool get hasUpload {
    final u = downloadUrl?.trim() ?? '';
    return u.isNotEmpty;
  }

  bool get hasNetworkImage {
    final u = downloadUrl?.trim() ?? '';
    return u.startsWith('https://') || u.startsWith('http://');
  }

  DigitalIdPage copyWith({
    int? index,
    DigitalIdPageKind? kind,
    String? title,
    String? downloadUrl,
    String? storagePath,
    String? contentType,
    DateTime? updatedAt,
    bool clearUpload = false,
  }) {
    return DigitalIdPage(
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
        if (updatedAt != null)
          'updatedAt': updatedAt!.toUtc().toIso8601String(),
      };

  factory DigitalIdPage.fromMap(Map<String, dynamic> data) {
    return DigitalIdPage(
      index: (data['index'] as num?)?.toInt() ?? 0,
      kind: DigitalIdPageKind.parse(data['kind'] as String?),
      title: (data['title'] as String?)?.trim().isNotEmpty == true
          ? (data['title'] as String).trim()
          : 'Page',
      downloadUrl: data['downloadUrl'] as String?,
      storagePath: data['storagePath'] as String?,
      contentType: data['contentType'] as String?,
      updatedAt: parseDigitalIdIso(data['updatedAt']),
    );
  }
}

DateTime? parseDigitalIdIso(Object? raw) {
  if (raw == null) return null;
  if (raw is DateTime) return raw.toUtc();
  final s = '$raw'.trim();
  if (s.isEmpty) return null;
  return DateTime.tryParse(s)?.toUtc();
}

List<DigitalIdPage> parseDigitalIdPages(Object? rawPages) {
  final pages = <DigitalIdPage>[];
  if (rawPages is List) {
    for (final item in rawPages) {
      if (item is Map) {
        pages.add(DigitalIdPage.fromMap(Map<String, dynamic>.from(item)));
      }
    }
  }
  pages.sort((a, b) => a.index.compareTo(b.index));
  return pages;
}
