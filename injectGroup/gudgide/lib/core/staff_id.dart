// Stable staff badge id + QR verification payload for employment ID cards.
// Why: event / in-person confirmation needs a scannable code without minting
// a new secret. The badge id is derived from the Auth uid so it never drifts.

/// Human-readable staff badge, e.g. `GG-A1B2C3D4`.
String staffBadgeIdForUid(String? uid) {
  final raw = (uid ?? '').trim();
  if (raw.isEmpty) return 'GG-PENDING';
  final clean = raw.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '').toUpperCase();
  if (clean.isEmpty) return 'GG-PENDING';
  final tail = clean.length <= 8
      ? clean.padLeft(8, '0')
      : clean.substring(clean.length - 8);
  return 'GG-$tail';
}

/// Compact QR payload for offline/event scanners.
///
/// Format: `gudgide:staff:v1|<uid>|<badge>|<role>`
String staffQrPayload({
  required String? uid,
  required String role,
  String? badgeId,
}) {
  final id = (uid ?? '').trim();
  final badge = (badgeId ?? staffBadgeIdForUid(id)).trim();
  final roleKey = role.trim().isEmpty ? 'staff' : role.trim();
  return 'gudgide:staff:v1|$id|$badge|$roleKey';
}
