/// Typed Path A responses from callable `analyseWorkspaceDocument`.
library;

/// Why: keep UI parsing free of `as` cast noise and unit-testable.
class WorkspaceDocReadFields {
  const WorkspaceDocReadFields({
    this.holderName,
    this.dateOfBirth,
    this.documentNumber,
    this.expiresAt,
    this.confidence = 'low',
    this.disclaimer =
        'Assistive only — not legal advice, not authenticity verification, and not a government check.',
    this.ok = true,
    this.error,
  });

  final String? holderName;
  final String? dateOfBirth;
  final String? documentNumber;
  final DateTime? expiresAt;
  final String confidence;
  final String disclaimer;
  final bool ok;
  final String? error;

  bool get hasAnySuggestion =>
      (holderName != null && holderName!.trim().isNotEmpty) ||
      (dateOfBirth != null && dateOfBirth!.trim().isNotEmpty) ||
      (documentNumber != null && documentNumber!.trim().isNotEmpty) ||
      expiresAt != null;

  static WorkspaceDocReadFields fromMap(Map<String, dynamic> data) {
    return WorkspaceDocReadFields(
      ok: data['ok'] != false,
      error: data['error']?.toString(),
      holderName: _nonEmpty(data['holderName']),
      dateOfBirth: _nonEmpty(data['dateOfBirth']),
      documentNumber: _nonEmpty(data['documentNumber']),
      expiresAt: _parseTime(data['expiresAt']),
      confidence: '${data['confidence'] ?? 'low'}',
      disclaimer: '${data['disclaimer'] ?? ''}'.trim().isEmpty
          ? 'Assistive only — not legal advice, not authenticity verification, and not a government check.'
          : '${data['disclaimer']}'.trim(),
    );
  }
}

class WorkspaceDocLeaseFlag {
  const WorkspaceDocLeaseFlag({
    required this.title,
    required this.detail,
    this.severity = 'info',
  });

  final String title;
  final String detail;
  final String severity;
}

class WorkspaceDocLeaseReview {
  const WorkspaceDocLeaseReview({
    required this.summary,
    this.flags = const [],
    this.citations = const [],
    this.disclaimer =
        'Assistive only — not legal advice, not authenticity verification, and not a government check.',
    this.ok = true,
    this.error,
  });

  final String summary;
  final List<WorkspaceDocLeaseFlag> flags;
  final List<({String title, String url})> citations;
  final String disclaimer;
  final bool ok;
  final String? error;

  /// Companion / Private AI prose for Path A lease flags (not legal advice).
  String toCompanionMessage() {
    final buf = StringBuffer();
    buf.writeln(
      'I have had a look at the written agreement you uploaded '
      '(assistive check only — not legal advice).',
    );
    buf.writeln();
    if (summary.isNotEmpty) {
      buf.writeln(summary);
      buf.writeln();
    }
    if (flags.isNotEmpty) {
      buf.writeln('Things to notice:');
      for (final flag in flags) {
        final label = flag.severity == 'high'
            ? 'High'
            : flag.severity == 'warn'
                ? 'Watch'
                : 'Info';
        buf.writeln('- [$label] ${flag.title}: ${flag.detail}');
      }
      buf.writeln();
    }
    buf.writeln(disclaimer);
    if (citations.isNotEmpty) {
      buf.writeln();
      buf.writeln('Published guidance:');
      for (final c in citations) {
        buf.writeln('- ${c.title}${c.url.isNotEmpty ? ' — ${c.url}' : ''}');
      }
    }
    buf.writeln();
    buf.write(
      'Tell me the viewing or lease date and any concerns, then we can '
      'close this step when you are ready.',
    );
    return buf.toString().trim();
  }

  static WorkspaceDocLeaseReview fromMap(Map<String, dynamic> data) {
    final flags = <WorkspaceDocLeaseFlag>[];
    final rawFlags = data['flags'];
    if (rawFlags is List) {
      for (final raw in rawFlags) {
        if (raw is! Map) continue;
        final m = Map<String, dynamic>.from(raw);
        flags.add(
          WorkspaceDocLeaseFlag(
            title: '${m['title'] ?? 'Flag'}'.trim(),
            detail: '${m['detail'] ?? ''}'.trim(),
            severity: '${m['severity'] ?? 'info'}'.trim(),
          ),
        );
      }
    }
    final citations = <({String title, String url})>[];
    final rawCitations = data['citations'];
    if (rawCitations is List) {
      for (final raw in rawCitations) {
        if (raw is! Map) continue;
        final m = Map<String, dynamic>.from(raw);
        final url = '${m['url'] ?? ''}'.trim();
        if (url.isEmpty) continue;
        citations.add((
          title: '${m['title'] ?? 'Source'}'.trim(),
          url: url,
        ));
      }
    }
    return WorkspaceDocLeaseReview(
      ok: data['ok'] != false,
      error: data['error']?.toString(),
      summary: '${data['summary'] ?? ''}'.trim().isEmpty
          ? 'No clear red flags from the text we could read.'
          : '${data['summary']}'.trim(),
      flags: flags,
      citations: citations,
      disclaimer: '${data['disclaimer'] ?? ''}'.trim().isEmpty
          ? 'Assistive only — not legal advice, not authenticity verification, and not a government check.'
          : '${data['disclaimer']}'.trim(),
    );
  }
}

String? _nonEmpty(Object? v) {
  if (v == null) return null;
  final s = '$v'.trim();
  return s.isEmpty ? null : s;
}

DateTime? _parseTime(Object? v) {
  if (v == null) return null;
  if (v is DateTime) return v.toUtc();
  final s = '$v'.trim();
  if (s.isEmpty) return null;
  return DateTime.tryParse(s)?.toUtc();
}
