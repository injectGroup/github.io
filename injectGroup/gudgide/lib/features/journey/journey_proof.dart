/// JRN-001 proof / revision contracts for Journey tasks.
library;

enum JourneyProofTier {
  /// Learn acknowledge / low-stakes — no medal weight when used alone.
  tier0,

  /// Document + AI audit (default submit path).
  tier1,

  /// External confirmation (booking ref format / partner clinic).
  tier2,

  /// Veteran stage escape — never Axis A medal weight.
  selfAttested,
}

enum RevisionSeverity {
  cosmetic,
  substantive,
  corrective,
}

JourneyProofTier parseProofTier(String? raw) {
  switch ((raw ?? '').trim()) {
    case 'tier0':
    case '0':
      return JourneyProofTier.tier0;
    case 'tier2':
    case '2':
      return JourneyProofTier.tier2;
    case 'selfAttested':
    case 'self_attested':
      return JourneyProofTier.selfAttested;
    default:
      return JourneyProofTier.tier1;
  }
}

String proofTierFirestore(JourneyProofTier t) => switch (t) {
      JourneyProofTier.tier0 => 'tier0',
      JourneyProofTier.tier1 => 'tier1',
      JourneyProofTier.tier2 => 'tier2',
      JourneyProofTier.selfAttested => 'self_attested',
    };

RevisionSeverity parseRevisionSeverity(String? raw) {
  switch ((raw ?? '').trim().toLowerCase()) {
    case 'cosmetic':
      return RevisionSeverity.cosmetic;
    case 'corrective':
      return RevisionSeverity.corrective;
    default:
      return RevisionSeverity.substantive;
  }
}

String revisionSeverityFirestore(RevisionSeverity s) => s.name;

/// Tier 2: basic airline PNR / booking-ref shape (letters+digits, 5–8).
bool looksLikeAirlineBookingRef(String raw) {
  final s = raw.trim().toUpperCase();
  return RegExp(r'^[A-Z0-9]{5,8}$').hasMatch(s);
}

/// Tier 2: IOM/clinic style reference (alphanumeric with optional dashes).
bool looksLikeClinicOrVacRef(String raw) {
  final s = raw.trim().toUpperCase();
  return RegExp(r'^[A-Z0-9-]{6,24}$').hasMatch(s) &&
      RegExp(r'[0-9]').hasMatch(s);
}
