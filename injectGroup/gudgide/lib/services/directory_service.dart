import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/directory_geo.dart';
import 'package:gudgide/core/discover_taxonomy.dart';
import 'package:gudgide/core/iso_countries.dart';

class DirectoryListing {
  const DirectoryListing({
    required this.id,
    required this.name,
    required this.category,
    required this.area,
    required this.blurb,
    this.hub,
    this.corridor,
    this.layer = DiscoverLayer.nearMe,
    this.lat,
    this.lng,
    this.address = '',
    this.phone = '',
    this.hours = '',
    this.sourceUrl = '',
    this.sourceLabel = '',
    this.verifiedAt,
    this.verificationStatus = 'verified',
    this.action,
    this.journeyTarget,
  });

  final String id;
  final String name;
  final String category;
  final String area;
  final String blurb;
  final String? hub;
  final String? corridor;
  final String layer;
  final double? lat;
  final double? lng;
  final String address;
  final String phone;
  final String hours;
  final String sourceUrl;
  final String sourceLabel;
  final DateTime? verifiedAt;
  final String verificationStatus;
  final String? action;
  final String? journeyTarget;

  bool get isEssentials => layer == DiscoverLayer.essentials;
  bool get isNearMe => !isEssentials;
  bool get hasCoords => lat != null && lng != null;
  bool get isPendingReview => verificationStatus == 'pending_review';

  String get categoryNormalized => DiscoverNearMeCategory.normalize(category);

  factory DirectoryListing.fromDoc(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>? ?? {};
    return DirectoryListing.fromMap(doc.id, d);
  }

  factory DirectoryListing.fromMap(String id, Map<String, dynamic> d) {
    DateTime? verified;
    final rawVerified = d['verifiedAt'];
    if (rawVerified is Timestamp) {
      verified = rawVerified.toDate();
    } else if (rawVerified is DateTime) {
      verified = rawVerified;
    }
    final lat = (d['lat'] as num?)?.toDouble();
    final lng = (d['lng'] as num?)?.toDouble();
    return DirectoryListing(
      id: id,
      name: d['name']?.toString() ?? 'Listing',
      category: d['category']?.toString() ?? DiscoverNearMeCategory.community,
      area: d['area']?.toString() ?? '',
      blurb: d['blurb']?.toString() ?? d['description']?.toString() ?? '',
      hub: d['hub']?.toString(),
      corridor: d['corridor']?.toString(),
      layer: d['layer']?.toString() ??
          (d['action'] != null
              ? DiscoverLayer.essentials
              : DiscoverLayer.nearMe),
      lat: lat,
      lng: lng,
      address: d['address']?.toString() ?? '',
      phone: d['phone']?.toString() ?? '',
      hours: d['hours']?.toString() ?? '',
      sourceUrl: d['sourceUrl']?.toString() ?? '',
      sourceLabel: d['sourceLabel']?.toString() ?? '',
      verifiedAt: verified,
      verificationStatus: d['verificationStatus']?.toString() ?? 'verified',
      action: d['action']?.toString(),
      journeyTarget: d['journeyTarget']?.toString(),
    );
  }
}

/// Firestore-backed Discover directory with local seed fallback.
class DirectoryService {
  DirectoryService({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  /// Why: travel desks are partner listings; hidden in v1 with FeatureFlags.companyListings.
  static bool isPartnerListing(DirectoryListing listing) =>
      listing.category == 'Travel' || listing.categoryNormalized == 'Travel';

  static const ukFallback = <DirectoryListing>[
    DirectoryListing(
      id: 'local-wc1-faith',
      name: 'Community church',
      category: DiscoverNearMeCategory.faith,
      area: 'London WC1',
      blurb: 'Sunday services and community welcome for Nigerian diaspora.',
      hub: 'WC1',
      corridor: 'UK',
      lat: 51.5200,
      lng: -0.1246,
      sourceLabel: 'Curated seed',
      verifiedAt: null,
    ),
    DirectoryListing(
      id: 'local-wc1-food',
      name: 'African grocery',
      category: DiscoverNearMeCategory.food,
      area: 'London WC1',
      blurb: 'Staples, spices, and home comforts from West Africa.',
      hub: 'WC1',
      corridor: 'UK',
      lat: 51.5305,
      lng: -0.1235,
    ),
    DirectoryListing(
      id: 'local-ec1-legal',
      name: 'Legal clinic (info)',
      category: DiscoverNearMeCategory.legal,
      area: 'London EC1',
      blurb: 'General information sessions — not personalised legal advice.',
      hub: 'EC1',
      corridor: 'UK',
      layer: DiscoverLayer.essentials,
      lat: 51.5246,
      lng: -0.0990,
      action: DiscoverListingAction.url,
      sourceUrl: 'https://www.gov.uk/find-a-legal-aid-adviser',
      sourceLabel: 'GOV.UK',
    ),
    DirectoryListing(
      id: 'local-b1-faith',
      name: 'Prayer fellowship',
      category: DiscoverNearMeCategory.faith,
      area: 'Birmingham B1',
      blurb: 'Prayer meetings and settlement support circles.',
      hub: 'B1',
      corridor: 'UK',
      lat: 52.4797,
      lng: -1.9026,
    ),
    DirectoryListing(
      id: 'local-b1-care',
      name: 'Afro barber & salon',
      category: DiscoverNearMeCategory.personalCare,
      area: 'Birmingham B1',
      blurb: 'Afro hair specialists serving the diaspora community.',
      hub: 'B1',
      corridor: 'UK',
      lat: 52.4820,
      lng: -1.9000,
    ),
    DirectoryListing(
      id: 'local-m1-food',
      name: 'African grocery',
      category: DiscoverNearMeCategory.food,
      area: 'Manchester M1',
      blurb: 'Staples, spices, and home comforts from West Africa.',
      hub: 'M1',
      corridor: 'UK',
      lat: 53.4794,
      lng: -2.2453,
    ),
    DirectoryListing(
      id: 'local-m1-community',
      name: 'Nigerian community association',
      category: DiscoverNearMeCategory.community,
      area: 'Manchester M1',
      blurb: 'Settlement meet-ups, housing tips, and peer support.',
      hub: 'M1',
      corridor: 'UK',
      lat: 53.4808,
      lng: -2.2426,
    ),
    DirectoryListing(
      id: 'local-eh1-faith',
      name: 'Community mosque',
      category: DiscoverNearMeCategory.faith,
      area: 'Edinburgh EH1',
      blurb: 'Open prayer times and local integration programmes.',
      hub: 'EH1',
      corridor: 'UK',
      lat: 55.9533,
      lng: -3.1883,
    ),
    DirectoryListing(
      id: 'local-cf10-care',
      name: 'Barber & salon',
      category: DiscoverNearMeCategory.personalCare,
      area: 'Cardiff CF10',
      blurb: 'Afro hair specialists serving the diaspora community.',
      hub: 'CF10',
      corridor: 'UK',
      lat: 51.4816,
      lng: -3.1791,
    ),
    DirectoryListing(
      id: 'local-leeds-food',
      name: 'West African supermarket',
      category: DiscoverNearMeCategory.food,
      area: 'Leeds',
      blurb: 'Groceries and halal butcher counter for the diaspora.',
      corridor: 'UK',
      lat: 53.8008,
      lng: -1.5491,
    ),
    DirectoryListing(
      id: 'local-bristol-health',
      name: 'Community health advice desk',
      category: DiscoverNearMeCategory.health,
      area: 'Bristol',
      blurb: 'Pointers for GP registration and NHS walk-in options — not clinical advice.',
      corridor: 'UK',
      lat: 51.4545,
      lng: -2.5879,
    ),
    // Doncaster / Stainforth — community-first Near Me for South Yorkshire.
    DirectoryListing(
      id: 'local-stainforth-library',
      name: 'Stainforth Library',
      category: DiscoverNearMeCategory.money,
      area: 'Stainforth DN7',
      blurb:
          'Public PCs, printing, and quiet space for forms — check opening hours before you visit.',
      hub: 'DN7',
      corridor: 'UK',
      lat: 53.5962,
      lng: -1.0278,
      address: 'Church Road, Stainforth, Doncaster',
      action: DiscoverListingAction.url,
      sourceUrl: 'https://www.doncaster.gov.uk/services/libraries',
      sourceLabel: 'Doncaster Council',
    ),
    DirectoryListing(
      id: 'local-stainforth-community',
      name: 'Stainforth community hub noticeboard',
      category: DiscoverNearMeCategory.community,
      area: 'Stainforth DN7',
      blurb:
          'Local groups, settlement meet-ups, and noticeboard pointers for newcomers in Stainforth / Hatfield.',
      hub: 'DN7',
      corridor: 'UK',
      lat: 53.5950,
      lng: -1.0245,
      sourceLabel: 'Curated seed',
    ),
    DirectoryListing(
      id: 'local-doncaster-civic',
      name: 'Doncaster Civic Office (Council)',
      category: DiscoverNearMeCategory.community,
      area: 'Doncaster DN1',
      blurb:
          'Council customer services for Council Tax, housing enquiries, and local authority contacts — not immigration advice.',
      hub: 'DN1',
      corridor: 'UK',
      lat: 53.5228,
      lng: -1.1287,
      address: 'Waterdale, Doncaster',
      action: DiscoverListingAction.url,
      sourceUrl: 'https://www.doncaster.gov.uk/',
      sourceLabel: 'Doncaster Council',
    ),
    DirectoryListing(
      id: 'local-doncaster-library',
      name: 'Doncaster Central Library',
      category: DiscoverNearMeCategory.money,
      area: 'Doncaster DN1',
      blurb:
          'Central library for printing, scanning, study space, and local information desks.',
      hub: 'DN1',
      corridor: 'UK',
      lat: 53.5235,
      lng: -1.1330,
      address: 'Waterdale, Doncaster',
      action: DiscoverListingAction.url,
      sourceUrl: 'https://www.doncaster.gov.uk/services/libraries',
      sourceLabel: 'Doncaster Council',
    ),
    DirectoryListing(
      id: 'local-doncaster-advice',
      name: 'Citizens Advice Doncaster',
      category: DiscoverNearMeCategory.legal,
      area: 'Doncaster DN1',
      blurb:
          'Generalist advice sessions — debt, benefits, housing. Not a substitute for regulated immigration advice.',
      hub: 'DN1',
      corridor: 'UK',
      lat: 53.5230,
      lng: -1.1310,
      action: DiscoverListingAction.url,
      sourceUrl: 'https://www.citizensadvice.org.uk/',
      sourceLabel: 'Citizens Advice',
    ),
    DirectoryListing(
      id: 'local-ess-oisc',
      name: 'Find an immigration adviser (OISC)',
      category: DiscoverNearMeCategory.legal,
      area: 'United Kingdom',
      blurb: 'Search the official register by postcode for regulated advisers.',
      corridor: 'UK',
      layer: DiscoverLayer.essentials,
      action: DiscoverListingAction.oiscSearch,
      sourceUrl: 'https://www.gov.uk/find-an-immigration-adviser',
      sourceLabel: 'GOV.UK',
    ),
    DirectoryListing(
      id: 'local-ess-gp',
      name: 'GP registration checklist',
      category: DiscoverNearMeCategory.health,
      area: 'United Kingdom',
      blurb: 'Open your Journey stages for NHS GP registration steps.',
      corridor: 'UK',
      layer: DiscoverLayer.essentials,
      action: DiscoverListingAction.journey,
      journeyTarget: 'journey.stages',
      sourceUrl: 'https://www.nhs.uk/nhs-services/gps/how-to-register-with-a-gp-surgery/',
      sourceLabel: 'NHS',
    ),
    DirectoryListing(
      id: 'local-ess-helpline',
      name: 'Modern slavery helpline',
      category: DiscoverNearMeCategory.community,
      area: 'United Kingdom',
      blurb: 'Confidential support if you or someone you know may be exploited.',
      corridor: 'UK',
      layer: DiscoverLayer.essentials,
      action: DiscoverListingAction.tel,
      phone: '08000121700',
      sourceUrl: 'https://www.modernslaveryhelpline.org/',
      sourceLabel: 'Modern Slavery Helpline',
    ),
    DirectoryListing(
      id: 'local-ess-consular',
      name: 'Nigerian High Commission (consular)',
      category: DiscoverNearMeCategory.money,
      area: 'London',
      blurb: 'Passport and attestation services — check opening times before you travel.',
      corridor: 'UK',
      layer: DiscoverLayer.essentials,
      action: DiscoverListingAction.url,
      sourceUrl: 'https://www.nigeriahc.org.uk/',
      sourceLabel: 'Official site',
      lat: 51.5090,
      lng: -0.1460,
    ),
  ];

  static const ngFallback = <DirectoryListing>[
    DirectoryListing(
      id: 'local-ng-visa',
      name: 'UK visa info hub',
      category: DiscoverNearMeCategory.legal,
      area: 'Lagos',
      blurb: 'Pre-departure briefings with GOV.UK fact sheets.',
      corridor: 'NG',
      lat: 6.5244,
      lng: 3.3792,
    ),
    DirectoryListing(
      id: 'local-ng-agency',
      name: 'Travel agency partner desk',
      category: 'Travel',
      area: 'Abuja',
      blurb: 'Flight and document pack coordination.',
      corridor: 'NG',
      lat: 9.0765,
      lng: 7.3986,
    ),
    DirectoryListing(
      id: 'local-ng-docs',
      name: 'Document prep centre',
      category: DiscoverNearMeCategory.money,
      area: 'Port Harcourt',
      blurb: 'Passport photos, certifications, and checklist support.',
      corridor: 'NG',
      lat: 4.8156,
      lng: 7.0498,
    ),
    DirectoryListing(
      id: 'local-ng-ess-immigration',
      name: 'Nigeria Immigration Service (official)',
      category: DiscoverNearMeCategory.legal,
      area: 'Nigeria',
      blurb:
          'Official immigration information — verify current entry rules yourself. '
          'Not personalised advice.',
      corridor: 'NG',
      layer: DiscoverLayer.essentials,
      action: DiscoverListingAction.url,
      sourceUrl: 'https://immigration.gov.ng/',
      sourceLabel: 'NIS',
    ),
    DirectoryListing(
      id: 'local-ng-ess-nimc',
      name: 'NIMC — National Identity (official)',
      category: DiscoverNearMeCategory.legal,
      area: 'Nigeria',
      blurb: 'NIN enrolment and identity services — use official NIMC channels only.',
      corridor: 'NG',
      layer: DiscoverLayer.essentials,
      action: DiscoverListingAction.url,
      sourceUrl: 'https://nimc.gov.ng/',
      sourceLabel: 'NIMC',
    ),
    DirectoryListing(
      id: 'local-ng-ess-cbn-banks',
      name: 'CBN — licensed banks directory',
      category: DiscoverNearMeCategory.money,
      area: 'Nigeria',
      blurb:
          'Prefer licensed banks listed by the Central Bank. Avoid advance-fee '
          '“account opening” agents.',
      corridor: 'NG',
      layer: DiscoverLayer.essentials,
      action: DiscoverListingAction.url,
      sourceUrl: 'https://www.cbn.gov.ng/',
      sourceLabel: 'CBN',
    ),
    DirectoryListing(
      id: 'local-ng-ess-housing-safety',
      name: 'Housing safety basics (settlement)',
      category: DiscoverNearMeCategory.community,
      area: 'Nigeria',
      blurb:
          'Prefer written agreements and verified viewings. Never pay large cash '
          'deposits to strangers before proof of ownership.',
      corridor: 'NG',
      layer: DiscoverLayer.essentials,
      action: DiscoverListingAction.url,
      sourceUrl: 'https://fha.gov.ng/',
      sourceLabel: 'Federal Housing Authority',
    ),
  ];

  /// Settlement directory follows destination; guide-market corridor is fallback.
  Future<List<DirectoryListing>> loadForMember({
    required Corridor corridor,
    String? destinationCountry,
  }) {
    if (isNgDestination(destinationCountry)) {
      return loadForCorridor(Corridor.nigeria);
    }
    if (effectiveDestinationCountry(destinationCountry) ==
        kUkDestinationCountryCode) {
      return loadForCorridor(Corridor.uk);
    }
    return loadForCorridor(corridor);
  }

  Future<List<DirectoryListing>> loadForCorridor(Corridor corridor) async {
    final want = corridor == Corridor.uk ? 'UK' : 'NG';
    try {
      final snap = await _db.collection('directoryListings').limit(120).get();
      final rows = snap.docs
          .map(DirectoryListing.fromDoc)
          .where((l) => (l.corridor ?? want).toUpperCase() == want)
          .toList();
      if (rows.isNotEmpty) return rows;
    } catch (_) {
      // Fall through to local seed.
    }
    return corridor == Corridor.uk ? ukFallback : ngFallback;
  }

  /// Near Me rows for [category], optionally within [radius] of [anchor].
  static List<DirectoryListing> filterNearMe({
    required List<DirectoryListing> all,
    required String categoryId,
    double? anchorLat,
    double? anchorLng,
    DiscoverRadius radius = DiscoverRadius.mi5,
  }) {
    final want = DiscoverNearMeCategory.normalize(categoryId);
    final near = all.where((l) {
      if (!l.isNearMe) return false;
      if (isPartnerListing(l)) return false;
      return l.categoryNormalized == want;
    }).toList();

    if (anchorLat == null ||
        anchorLng == null ||
        radius.miles == null) {
      return near;
    }

    final maxMiles = radius.miles!;
    final scored = <({DirectoryListing listing, double miles})>[];
    for (final l in near) {
      if (!l.hasCoords) {
        // Why: include un-geocoded curated rows at UK-wide only.
        continue;
      }
      final m = milesBetween(
        lat1: anchorLat,
        lng1: anchorLng,
        lat2: l.lat!,
        lng2: l.lng!,
      );
      if (m <= maxMiles) {
        scored.add((listing: l, miles: m));
      }
    }
    scored.sort((a, b) => a.miles.compareTo(b.miles));
    return [for (final s in scored) s.listing];
  }

  static double? distanceMiles({
    required DirectoryListing listing,
    double? anchorLat,
    double? anchorLng,
  }) {
    if (anchorLat == null ||
        anchorLng == null ||
        !listing.hasCoords) {
      return null;
    }
    return milesBetween(
      lat1: anchorLat,
      lng1: anchorLng,
      lat2: listing.lat!,
      lng2: listing.lng!,
    );
  }

  static List<DirectoryListing> filterEssentials(List<DirectoryListing> all) {
    return all
        .where((l) => l.isEssentials && !isPartnerListing(l))
        .toList();
  }
}
