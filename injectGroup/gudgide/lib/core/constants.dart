/// Legal and brand constants for gudgide — one Recapture company, dual registration.
///
/// Why: UK and Nigeria filings are the same company (legal requirements + local
/// customer service). Public surfaces only need name, registration, and office.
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

  /// Header caption under the wordmark — AI-first without renaming the brand.
  /// Kept for Settings / docs; launch + onboarding chat no longer show it.
  static const brandCaption = 'Your AI companion in the diaspora';

  /// Launch-screen body under the General AI hero (no separate companion headline).
  static const aiLaunchBody =
      'Hello! I am your AI companion for the entire diaspora journey. '
      'From your first visa application to buying your first home in the UK, '
      'I combine community wisdom, human experts, and verified rules to give you '
      'clear next steps. Zero guesswork, for life.';

  /// Legal trading name used by Recapture Me Ltd / RECAPTURE LTD (Nigeria).
  static const tradingName = 'gudgide';

  /// United Kingdom registration (same Recapture company).
  static const ukCompanyName = 'Recapture Me Ltd';
  static const ukCompanyNumber = '15110753';
  static const ukJurisdiction = 'England and Wales';
  static const ukAddress =
      'Suit 15 Woodfield Business Centre, Carr Hill, Doncaster DN4 8DE';

  /// Nigeria registration / CAC (same Recapture company).
  static const ngCompanyName = 'RECAPTURE LTD';
  static const ngDisplayName = 'Recapture Ltd (Nigeria)';
  static const ngRcNumber = '7734270';
  static const ngRegisteredAddress =
      '24, Moleye Street, Yaba, Lagos State, Nigeria';

  static const currentSic = ['70229', '79110', '82190'];
  static const plannedSic = ['85609', '78109', '78300'];

  /// Legacy alias used by existing widgets.
  static const address = ukAddress;
}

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
  /// British citizen relocating / returning — not a visa route.
  britishCitizen,
  other,
}

extension MigrationPathwayLabel on MigrationPathway {
  /// Individual-facing labels (who I am), not plural group categories.
  String get label => switch (this) {
        MigrationPathway.students => 'Student',
        MigrationPathway.workers => 'Worker',
        MigrationPathway.asylum => 'Asylum / Humanitarian applicant',
        MigrationPathway.family => 'Family / Dependant',
        MigrationPathway.visitors => 'Short-term / Business visitor',
        MigrationPathway.temporaryReligious => 'Temporary / Religious worker',
        MigrationPathway.innovator => 'Innovator Founder / Scale-up',
        MigrationPathway.ancestryYms => 'UK Ancestry / Youth Mobility',
        MigrationPathway.britishCitizen =>
          'British citizen — relocating / returning',
        MigrationPathway.other => 'Other / Unsure',
      };
}

/// Pathway chips ordered for the user's declared nationalities.
List<MigrationPathway> pathwaysForNationalities(Iterable<String> nationalities) {
  final codes = nationalities.map((c) => c.trim().toUpperCase()).toSet();
  final hasGb = codes.contains('GB');
  if (!hasGb) {
    return MigrationPathway.values
        .where((p) => p != MigrationPathway.britishCitizen)
        .toList(growable: false);
  }
  // Why: British dual nationals usually need citizen relocation, not visa routes —
  // but keep visa pathways available for edge cases (helping someone else, etc.).
  return [
    MigrationPathway.britishCitizen,
    ...MigrationPathway.values.where((p) => p != MigrationPathway.britishCitizen),
  ];
}
