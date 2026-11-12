/// Legal and brand constants for GudGuide (Recapture Me Ltd).
class GudGuideLegal {
  static const brand = 'GudGuide';
  static const tradingLine =
      'GudGide is a trading name of Recapture Me Ltd, registered in England and Wales (Company No. 15110753).';
  static const address =
      'Suit 15 Woodfield Business Centre, Carr Hill, Doncaster DN4 8DE';
  static const currentSic = ['70229', '79110', '82190'];
  static const plannedSic = ['85609', '78109', '78300'];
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
