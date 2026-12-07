/// Legal and brand constants for gudgide: Recapture Me Ltd (UK operator) and
/// RECAPTURE LTD (Nigeria, separate company for Nigeria web customers).
///
/// Why: each contracting party must be named accurately for consumer law and
/// store accounts. Public surfaces only need name, registration, and office.
/// Filings detail and personal contacts stay out of in-app legal copy.
class GudGideLegal {
  /// Stylised product mark used in casual UI (domains/package remain `gudgide`).
  /// Why: keep the wordmark as **gudgide** — signal AI in caption/launch, not by
  /// renaming the product to “Gudgide AI”.
  static const brand = 'gudgide';

  /// Handshake companion mark — solid filled silhouette (legacy / tintable white).
  static const logoAsset = 'assets/brand/gudgide_logo.png';

  /// Filled white mark for dark surfaces (no ColorFilter needed).
  static const logoAssetWhite = 'assets/brand/gudgide_logo_white.png';

  /// Filled black mark for light surfaces (no ColorFilter needed).
  static const logoAssetBlack = 'assets/brand/gudgide_logo_black.png';

  /// Cold-start: open left hand (white outline, transparent plate).
  static const launchHandLeft = 'assets/brand/launch/hand_left.png';

  /// Cold-start: open right hand (white outline, transparent plate).
  static const launchHandRight = 'assets/brand/launch/hand_right.png';

  /// Cold-start settle: clasped handshake logo (white outline, transparent plate).
  static const launchHandsClasped = 'assets/brand/launch/hands_clasped.png';

  /// Header caption under the wordmark — AI-first without renaming the brand.
  /// Kept for Settings / docs; launch + onboarding chat no longer show it.
  static const brandCaption = 'Your AI companion in the diaspora';

  /// Launch-screen body under the General AI hero (no separate companion headline).
  static const aiLaunchBody =
      'Welcome to your diaspora companion. We turn the stress of moving and living abroad '
      'into a clear, step-by-step roadmap—blending AI guidance, real community '
      'wisdom, and human experts so you can land, settle, and thrive.';

  /// Legal trading name used by Recapture Me Ltd and, for Nigeria web, RECAPTURE LTD.
  static const tradingName = 'gudgide';

  /// Formal legal notices contact (UK ECR 2002 needs an easy email contact).
  static const contactEmail = 'team@gudgide.com';

  /// United Kingdom registration (operator, holds store accounts).
  static const ukCompanyName = 'Recapture Me Ltd';
  static const ukCompanyNumber = '15110753';
  static const ukJurisdiction = 'England and Wales';
  static const ukAddress =
      'Suit 15 Woodfield Business Centre, Carr Hill, Doncaster DN4 8DE';

  /// Public Companies House filing for [ukCompanyNumber].
  static const ukCompaniesHouseUrl =
      'https://find-and-update.company-information.service.gov.uk/company/$ukCompanyNumber';

  /// Nigeria registration / CAC (separate company, Nigeria web customers).
  static const ngCompanyName = 'RECAPTURE LTD';
  static const ngDisplayName = 'Recapture Ltd (Nigeria)';
  static const ngRcNumber = '7734270';
  static const ngRegisteredAddress =
      '24, Moleye Street, Yaba, Lagos State, Nigeria';

  /// Official CAC public search portal — verify RC [ngRcNumber] there.
  static const ngCacPortalUrl = 'https://search.cac.gov.ng/';

  /// Product trust copy (onboarding) — protections only, no company filings.
  ///
  /// Why: member UI must stay true as corridors grow via partners without local
  /// entities. Company names, numbers, and registry links live only in Legal.
  static const onboardingTrustMessage =
      'You are protected. Clear pricing, safety rules, and a real support path '
      'are part of how gudgide works. Open Legal → Customer Protection anytime '
      'for the full commitments and who operates the service.';

  /// Profile / Settings trust strip — short; taps open Customer Protection.
  static const profileTrustMessage =
      'You are protected by our Customer Protection commitments. '
      'Tap to read the policy — registered operators are listed there.';

  /// Registry verify links for legal operator cards only (not product chrome).
  static const registryVerifyLinks = <GudGideRegistryLink>[
    GudGideRegistryLink(
      label: 'Companies House (UK)',
      url: ukCompaniesHouseUrl,
    ),
    GudGideRegistryLink(
      label: 'CAC (Nigeria)',
      url: ngCacPortalUrl,
    ),
  ];

  static const currentSic = ['70229', '79110', '82190'];
  static const plannedSic = ['85609', '78109', '78300'];

  /// Legacy alias used by existing widgets.
  static const address = ukAddress;
}

/// Public registry verify link for trust surfaces (onboarding chat).
class GudGideRegistryLink {
  const GudGideRegistryLink({required this.label, required this.url});

  final String label;
  final String url;
}

/// Legacy hub outcodes kept for docs/history only — Discover no longer filters by these.
@Deprecated('Discover uses profile geolocation + Settlement Essentials; do not gate listings on hubs.')
class UkHubs {
  static const postcodes = ['WC1', 'EC1', 'B1', 'M1', 'EH1', 'CF10'];
}

enum Corridor { nigeria, uk }

enum MigrationPathway {
  students,
  workers,
  asylum,
  family,
  visitors,
  temporaryReligious,
  innovator,
  ancestryYms,
  /// British citizen relocating / returning — not a visa route (destination GB).
  britishCitizen,
  /// Nigerian citizen relocating / returning — not a visa route (destination NG).
  nigerianCitizen,
  other,
}

/// UK-only visa-style routes — hidden when destination is Nigeria.
const kUkOnlyMigrationPathways = <MigrationPathway>{
  MigrationPathway.asylum,
  MigrationPathway.innovator,
  MigrationPathway.ancestryYms,
  MigrationPathway.britishCitizen,
};

extension MigrationPathwayLabel on MigrationPathway {
  /// Individual-facing labels (who I am), not plural group categories.
  ///
  /// Prefer [labelForDestination] when destination is known so NG never shows
  /// UKVI-shaped wording (CAS/CoS/Ancestry).
  String get label => labelForDestination(null);

  String labelForDestination(String? destinationCountry) {
    final ng = (destinationCountry ?? '').trim().toUpperCase() == 'NG';
    return switch (this) {
      MigrationPathway.students => ng ? 'Student (Nigeria)' : 'Student',
      MigrationPathway.workers => ng ? 'Worker (Nigeria)' : 'Worker',
      MigrationPathway.asylum => 'Asylum / Humanitarian applicant',
      MigrationPathway.family =>
        ng ? 'Family / Dependant (Nigeria)' : 'Family / Dependant',
      MigrationPathway.visitors => ng
          ? 'Short-term / Business visitor (Nigeria)'
          : 'Short-term / Business visitor',
      MigrationPathway.temporaryReligious => ng
          ? 'Temporary / Religious worker (Nigeria)'
          : 'Temporary / Religious worker',
      MigrationPathway.innovator => 'Innovator Founder / Scale-up',
      MigrationPathway.ancestryYms => 'UK Ancestry / Youth Mobility',
      MigrationPathway.britishCitizen =>
        'British citizen — relocating / returning',
      MigrationPathway.nigerianCitizen =>
        'Nigerian citizen — relocating / returning',
      MigrationPathway.other => 'Other / Unsure',
    };
  }
}

/// Pathway chips for nationality + destination (destination-correct).
///
/// Prefer [pathwaysForProfile]. Kept for older call sites / tests.
List<MigrationPathway> pathwaysForNationalities(Iterable<String> nationalities) {
  return pathwaysForProfile(
    nationalities: nationalities,
    destinationCountry: 'GB',
  );
}

/// Pathway chips ordered for declared nationalities and destination country.
List<MigrationPathway> pathwaysForProfile({
  required Iterable<String> nationalities,
  String? destinationCountry,
}) {
  final codes = nationalities.map((c) => c.trim().toUpperCase()).toSet();
  final dest = (destinationCountry ?? '').trim().toUpperCase();
  final toNg = dest == 'NG';

  if (toNg) {
    final shared = MigrationPathway.values.where(
      (p) =>
          p != MigrationPathway.britishCitizen &&
          !kUkOnlyMigrationPathways.contains(p) &&
          p != MigrationPathway.nigerianCitizen,
    );
    final hasNg = codes.contains('NG');
    if (!hasNg) {
      return [...shared];
    }
    return [
      MigrationPathway.nigerianCitizen,
      ...shared,
    ];
  }

  final hasGb = codes.contains('GB');
  final withoutCitizen = MigrationPathway.values.where(
    (p) =>
        p != MigrationPathway.britishCitizen &&
        p != MigrationPathway.nigerianCitizen,
  );
  if (!hasGb) {
    return withoutCitizen.toList(growable: false);
  }
  // Why: British dual nationals usually need citizen relocation, not visa routes —
  // but keep visa pathways available for edge cases (helping someone else, etc.).
  return [
    MigrationPathway.britishCitizen,
    ...withoutCitizen,
  ];
}

/// Whether [pathway] is valid for [destinationCountry] given [nationalities].
bool pathwayAllowedForProfile({
  required MigrationPathway pathway,
  required Iterable<String> nationalities,
  String? destinationCountry,
}) {
  return pathwaysForProfile(
    nationalities: nationalities,
    destinationCountry: destinationCountry,
  ).contains(pathway);
}
