/// Legal and brand constants for GudGuide — dual UK + Nigeria Recapture entities.
class GudGuideLegal {
  static const brand = 'GudGuide';
  static const tradingName = 'GudGide / GudGuide';

  /// United Kingdom operating company.
  static const ukCompanyName = 'Recapture Me Ltd';
  static const ukCompanyNumber = '15110753';
  static const ukJurisdiction = 'England and Wales';
  static const ukAddress =
      'Suit 15 Woodfield Business Centre, Carr Hill, Doncaster DN4 8DE';
  static const ukTradingLine =
      'GudGide is a trading name of Recapture Me Ltd, registered in England and Wales (Company No. 15110753).';

  /// Nigeria operating company (CAC).
  static const ngCompanyName = 'RECAPTURE LTD';
  static const ngDisplayName = 'Recapture Ltd (Nigeria)';
  static const ngRcNumber = '7734270';
  static const ngRegistrationDate = '22 July 2024';
  static const ngCompanyType = 'Private Company Limited by Shares';
  static const ngRegisteredAddress =
      '24, Moleye Street, Yaba, Lagos State, Nigeria';
  static const ngHeadOfficePostCode = 'NIL';
  static const ngEmail = 'abdulkadirhaldu@gmail.com';
  static const ngStatus = 'ACTIVE';
  static const ngPrincipalActivity =
      'Travel agency activities, mobile biometric capture, identity and travel document management.';
  static const ngAccountsDue = 'Made up to 22/01/2025 / Due by 22/01/2026';
  static const ngShareCapital =
      '30,000,000 (Thirty Million Naira) ordinary share capital';

  static const currentSic = ['70229', '79110', '82190'];
  static const plannedSic = ['85609', '78109', '78300'];

  /// Short dual-entity line for footers.
  static const dualEntitySummary =
      'GudGuide is operated by Recapture Me Ltd (UK, Company No. 15110753) and RECAPTURE LTD (Nigeria, RC 7734270).';

  /// Legacy aliases used by existing widgets.
  static const tradingLine = ukTradingLine;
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
  other,
}

extension MigrationPathwayLabel on MigrationPathway {
  String get label => switch (this) {
        MigrationPathway.students => 'Students',
        MigrationPathway.workers => 'Workers',
        MigrationPathway.asylum => 'Asylum & Humanitarian',
        MigrationPathway.family => 'Family & Dependants',
        MigrationPathway.visitors => 'Short-Term & Business Visitors',
        MigrationPathway.temporaryReligious => 'Temporary & Religious Workers',
        MigrationPathway.innovator => 'Innovator Founder & Scale-up',
        MigrationPathway.ancestryYms => 'UK Ancestry & Youth Mobility',
        MigrationPathway.other => 'Other / Unsure',
      };
}
