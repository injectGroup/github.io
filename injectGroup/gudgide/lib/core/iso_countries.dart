/// ISO 3166-1 alpha-2 country list for explicit onboarding declarations.
///
/// Why: passport nationality and residence are user-declared. Curated common
/// set + diaspora-heavy entries; searchable in the picker — no third-party
/// package.
class IsoCountry {
  const IsoCountry({required this.code, required this.name});

  /// ISO 3166-1 alpha-2 (e.g. `NG`, `GB`).
  final String code;
  final String name;

  String get label => '$name ($code)';
}

/// Household relocating with the user now.
enum HouseholdStatus {
  solo,
  partner,
  children,
  partnerAndChildren,
}

extension HouseholdStatusLabel on HouseholdStatus {
  String get label => switch (this) {
        HouseholdStatus.solo => 'Solo',
        HouseholdStatus.partner => 'With partner',
        HouseholdStatus.children => 'With children',
        HouseholdStatus.partnerAndChildren => 'Partner and children',
      };
}

/// Future family sponsorship intent (asked when household is Solo).
enum FutureFamilySponsorship {
  yes,
  no,
  unsure,
}

extension FutureFamilySponsorshipLabel on FutureFamilySponsorship {
  String get label => switch (this) {
        FutureFamilySponsorship.yes => 'Yes',
        FutureFamilySponsorship.no => 'No',
        FutureFamilySponsorship.unsure => 'Not sure yet',
      };
}

/// Gudgide relocation destinations for this product (NG↔UK).
const kUkDestinationCountryCode = 'GB';
const kNgDestinationCountryCode = 'NG';

/// Normalise destination ISO; null/empty → GB (legacy members).
String effectiveDestinationCountry(String? code) {
  final c = (code ?? '').trim().toUpperCase();
  if (c.length == 2) return c;
  return kUkDestinationCountryCode;
}

bool isNgDestination(String? code) =>
    effectiveDestinationCountry(code) == kNgDestinationCountryCode;

class IsoCountries {
  IsoCountries._();

  static const List<IsoCountry> all = [
    IsoCountry(code: 'AF', name: 'Afghanistan'),
    IsoCountry(code: 'AL', name: 'Albania'),
    IsoCountry(code: 'DZ', name: 'Algeria'),
    IsoCountry(code: 'AS', name: 'American Samoa'),
    IsoCountry(code: 'AD', name: 'Andorra'),
    IsoCountry(code: 'AO', name: 'Angola'),
    IsoCountry(code: 'AI', name: 'Anguilla'),
    IsoCountry(code: 'AG', name: 'Antigua and Barbuda'),
    IsoCountry(code: 'AR', name: 'Argentina'),
    IsoCountry(code: 'AM', name: 'Armenia'),
    IsoCountry(code: 'AU', name: 'Australia'),
    IsoCountry(code: 'AT', name: 'Austria'),
    IsoCountry(code: 'AZ', name: 'Azerbaijan'),
    IsoCountry(code: 'BS', name: 'Bahamas'),
    IsoCountry(code: 'BH', name: 'Bahrain'),
    IsoCountry(code: 'BD', name: 'Bangladesh'),
    IsoCountry(code: 'BB', name: 'Barbados'),
    IsoCountry(code: 'BY', name: 'Belarus'),
    IsoCountry(code: 'BE', name: 'Belgium'),
    IsoCountry(code: 'BZ', name: 'Belize'),
    IsoCountry(code: 'BJ', name: 'Benin'),
    IsoCountry(code: 'BM', name: 'Bermuda'),
    IsoCountry(code: 'BT', name: 'Bhutan'),
    IsoCountry(code: 'BO', name: 'Bolivia'),
    IsoCountry(code: 'BA', name: 'Bosnia and Herzegovina'),
    IsoCountry(code: 'BW', name: 'Botswana'),
    IsoCountry(code: 'BR', name: 'Brazil'),
    IsoCountry(code: 'BN', name: 'Brunei'),
    IsoCountry(code: 'BG', name: 'Bulgaria'),
    IsoCountry(code: 'BF', name: 'Burkina Faso'),
    IsoCountry(code: 'BI', name: 'Burundi'),
    IsoCountry(code: 'CV', name: 'Cabo Verde'),
    IsoCountry(code: 'KH', name: 'Cambodia'),
    IsoCountry(code: 'CM', name: 'Cameroon'),
    IsoCountry(code: 'CA', name: 'Canada'),
    IsoCountry(code: 'KY', name: 'Cayman Islands'),
    IsoCountry(code: 'CF', name: 'Central African Republic'),
    IsoCountry(code: 'TD', name: 'Chad'),
    IsoCountry(code: 'CL', name: 'Chile'),
    IsoCountry(code: 'CN', name: 'China'),
    IsoCountry(code: 'CO', name: 'Colombia'),
    IsoCountry(code: 'KM', name: 'Comoros'),
    IsoCountry(code: 'CG', name: 'Congo'),
    IsoCountry(code: 'CD', name: 'Congo (DRC)'),
    IsoCountry(code: 'CR', name: 'Costa Rica'),
    IsoCountry(code: 'CI', name: "Côte d'Ivoire"),
    IsoCountry(code: 'HR', name: 'Croatia'),
    IsoCountry(code: 'CU', name: 'Cuba'),
    IsoCountry(code: 'CY', name: 'Cyprus'),
    IsoCountry(code: 'CZ', name: 'Czechia'),
    IsoCountry(code: 'DK', name: 'Denmark'),
    IsoCountry(code: 'DJ', name: 'Djibouti'),
    IsoCountry(code: 'DM', name: 'Dominica'),
    IsoCountry(code: 'DO', name: 'Dominican Republic'),
    IsoCountry(code: 'EC', name: 'Ecuador'),
    IsoCountry(code: 'EG', name: 'Egypt'),
    IsoCountry(code: 'SV', name: 'El Salvador'),
    IsoCountry(code: 'GQ', name: 'Equatorial Guinea'),
    IsoCountry(code: 'ER', name: 'Eritrea'),
    IsoCountry(code: 'EE', name: 'Estonia'),
    IsoCountry(code: 'SZ', name: 'Eswatini'),
    IsoCountry(code: 'ET', name: 'Ethiopia'),
    IsoCountry(code: 'FJ', name: 'Fiji'),
    IsoCountry(code: 'FI', name: 'Finland'),
    IsoCountry(code: 'FR', name: 'France'),
    IsoCountry(code: 'GA', name: 'Gabon'),
    IsoCountry(code: 'GM', name: 'Gambia'),
    IsoCountry(code: 'GE', name: 'Georgia'),
    IsoCountry(code: 'DE', name: 'Germany'),
    IsoCountry(code: 'GH', name: 'Ghana'),
    IsoCountry(code: 'GI', name: 'Gibraltar'),
    IsoCountry(code: 'GR', name: 'Greece'),
    IsoCountry(code: 'GD', name: 'Grenada'),
    IsoCountry(code: 'GT', name: 'Guatemala'),
    IsoCountry(code: 'GN', name: 'Guinea'),
    IsoCountry(code: 'GW', name: 'Guinea-Bissau'),
    IsoCountry(code: 'GY', name: 'Guyana'),
    IsoCountry(code: 'HT', name: 'Haiti'),
    IsoCountry(code: 'HN', name: 'Honduras'),
    IsoCountry(code: 'HK', name: 'Hong Kong'),
    IsoCountry(code: 'HU', name: 'Hungary'),
    IsoCountry(code: 'IS', name: 'Iceland'),
    IsoCountry(code: 'IN', name: 'India'),
    IsoCountry(code: 'ID', name: 'Indonesia'),
    IsoCountry(code: 'IR', name: 'Iran'),
    IsoCountry(code: 'IQ', name: 'Iraq'),
    IsoCountry(code: 'IE', name: 'Ireland'),
    IsoCountry(code: 'IL', name: 'Israel'),
    IsoCountry(code: 'IT', name: 'Italy'),
    IsoCountry(code: 'JM', name: 'Jamaica'),
    IsoCountry(code: 'JP', name: 'Japan'),
    IsoCountry(code: 'JO', name: 'Jordan'),
    IsoCountry(code: 'KZ', name: 'Kazakhstan'),
    IsoCountry(code: 'KE', name: 'Kenya'),
    IsoCountry(code: 'KW', name: 'Kuwait'),
    IsoCountry(code: 'KG', name: 'Kyrgyzstan'),
    IsoCountry(code: 'LA', name: 'Laos'),
    IsoCountry(code: 'LV', name: 'Latvia'),
    IsoCountry(code: 'LB', name: 'Lebanon'),
    IsoCountry(code: 'LS', name: 'Lesotho'),
    IsoCountry(code: 'LR', name: 'Liberia'),
    IsoCountry(code: 'LY', name: 'Libya'),
    IsoCountry(code: 'LI', name: 'Liechtenstein'),
    IsoCountry(code: 'LT', name: 'Lithuania'),
    IsoCountry(code: 'LU', name: 'Luxembourg'),
    IsoCountry(code: 'MO', name: 'Macao'),
    IsoCountry(code: 'MG', name: 'Madagascar'),
    IsoCountry(code: 'MW', name: 'Malawi'),
    IsoCountry(code: 'MY', name: 'Malaysia'),
    IsoCountry(code: 'MV', name: 'Maldives'),
    IsoCountry(code: 'ML', name: 'Mali'),
    IsoCountry(code: 'MT', name: 'Malta'),
    IsoCountry(code: 'MR', name: 'Mauritania'),
    IsoCountry(code: 'MU', name: 'Mauritius'),
    IsoCountry(code: 'MX', name: 'Mexico'),
    IsoCountry(code: 'MD', name: 'Moldova'),
    IsoCountry(code: 'MC', name: 'Monaco'),
    IsoCountry(code: 'MN', name: 'Mongolia'),
    IsoCountry(code: 'ME', name: 'Montenegro'),
    IsoCountry(code: 'MA', name: 'Morocco'),
    IsoCountry(code: 'MZ', name: 'Mozambique'),
    IsoCountry(code: 'MM', name: 'Myanmar'),
    IsoCountry(code: 'NA', name: 'Namibia'),
    IsoCountry(code: 'NP', name: 'Nepal'),
    IsoCountry(code: 'NL', name: 'Netherlands'),
    IsoCountry(code: 'NZ', name: 'New Zealand'),
    IsoCountry(code: 'NI', name: 'Nicaragua'),
    IsoCountry(code: 'NE', name: 'Niger'),
    IsoCountry(code: 'NG', name: 'Nigeria'),
    IsoCountry(code: 'KP', name: 'North Korea'),
    IsoCountry(code: 'MK', name: 'North Macedonia'),
    IsoCountry(code: 'NO', name: 'Norway'),
    IsoCountry(code: 'OM', name: 'Oman'),
    IsoCountry(code: 'PK', name: 'Pakistan'),
    IsoCountry(code: 'PS', name: 'Palestine'),
    IsoCountry(code: 'PA', name: 'Panama'),
    IsoCountry(code: 'PG', name: 'Papua New Guinea'),
    IsoCountry(code: 'PY', name: 'Paraguay'),
    IsoCountry(code: 'PE', name: 'Peru'),
    IsoCountry(code: 'PH', name: 'Philippines'),
    IsoCountry(code: 'PL', name: 'Poland'),
    IsoCountry(code: 'PT', name: 'Portugal'),
    IsoCountry(code: 'QA', name: 'Qatar'),
    IsoCountry(code: 'RO', name: 'Romania'),
    IsoCountry(code: 'RU', name: 'Russia'),
    IsoCountry(code: 'RW', name: 'Rwanda'),
    IsoCountry(code: 'KN', name: 'Saint Kitts and Nevis'),
    IsoCountry(code: 'LC', name: 'Saint Lucia'),
    IsoCountry(code: 'VC', name: 'Saint Vincent and the Grenadines'),
    IsoCountry(code: 'WS', name: 'Samoa'),
    IsoCountry(code: 'SM', name: 'San Marino'),
    IsoCountry(code: 'ST', name: 'Sao Tome and Principe'),
    IsoCountry(code: 'SA', name: 'Saudi Arabia'),
    IsoCountry(code: 'SN', name: 'Senegal'),
    IsoCountry(code: 'RS', name: 'Serbia'),
    IsoCountry(code: 'SC', name: 'Seychelles'),
    IsoCountry(code: 'SL', name: 'Sierra Leone'),
    IsoCountry(code: 'SG', name: 'Singapore'),
    IsoCountry(code: 'SK', name: 'Slovakia'),
    IsoCountry(code: 'SI', name: 'Slovenia'),
    IsoCountry(code: 'SO', name: 'Somalia'),
    IsoCountry(code: 'ZA', name: 'South Africa'),
    IsoCountry(code: 'KR', name: 'South Korea'),
    IsoCountry(code: 'SS', name: 'South Sudan'),
    IsoCountry(code: 'ES', name: 'Spain'),
    IsoCountry(code: 'LK', name: 'Sri Lanka'),
    IsoCountry(code: 'SD', name: 'Sudan'),
    IsoCountry(code: 'SR', name: 'Suriname'),
    IsoCountry(code: 'SE', name: 'Sweden'),
    IsoCountry(code: 'CH', name: 'Switzerland'),
    IsoCountry(code: 'SY', name: 'Syria'),
    IsoCountry(code: 'TW', name: 'Taiwan'),
    IsoCountry(code: 'TJ', name: 'Tajikistan'),
    IsoCountry(code: 'TZ', name: 'Tanzania'),
    IsoCountry(code: 'TH', name: 'Thailand'),
    IsoCountry(code: 'TL', name: 'Timor-Leste'),
    IsoCountry(code: 'TG', name: 'Togo'),
    IsoCountry(code: 'TT', name: 'Trinidad and Tobago'),
    IsoCountry(code: 'TN', name: 'Tunisia'),
    IsoCountry(code: 'TR', name: 'Türkiye'),
    IsoCountry(code: 'TM', name: 'Turkmenistan'),
    IsoCountry(code: 'UG', name: 'Uganda'),
    IsoCountry(code: 'UA', name: 'Ukraine'),
    IsoCountry(code: 'AE', name: 'United Arab Emirates'),
    IsoCountry(code: 'GB', name: 'United Kingdom'),
    IsoCountry(code: 'US', name: 'United States'),
    IsoCountry(code: 'UY', name: 'Uruguay'),
    IsoCountry(code: 'UZ', name: 'Uzbekistan'),
    IsoCountry(code: 'VU', name: 'Vanuatu'),
    IsoCountry(code: 'VE', name: 'Venezuela'),
    IsoCountry(code: 'VN', name: 'Vietnam'),
    IsoCountry(code: 'YE', name: 'Yemen'),
    IsoCountry(code: 'ZM', name: 'Zambia'),
    IsoCountry(code: 'ZW', name: 'Zimbabwe'),
  ];

  /// Diaspora-heavy shortcuts shown above the full searchable list.
  static const List<String> suggestedCodes = [
    'NG',
    'GB',
    'GH',
    'KE',
    'ZA',
    'US',
    'CA',
    'IE',
    'IN',
    'PK',
  ];

  static IsoCountry? byCode(String? code) {
    if (code == null || code.isEmpty) return null;
    final upper = code.trim().toUpperCase();
    for (final c in all) {
      if (c.code == upper) return c;
    }
    return null;
  }

  static String labelFor(String? code) {
    final c = byCode(code);
    if (c != null) return c.label;
    if (code == null || code.trim().isEmpty) return 'Not set';
    return code.trim().toUpperCase();
  }

  static List<IsoCountry> search(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return all;
    return all
        .where(
          (c) =>
              c.name.toLowerCase().contains(q) ||
              c.code.toLowerCase().contains(q),
        )
        .toList(growable: false);
  }

  static List<IsoCountry> get suggested {
    final out = <IsoCountry>[];
    for (final code in suggestedCodes) {
      final c = byCode(code);
      if (c != null) out.add(c);
    }
    return out;
  }
}
