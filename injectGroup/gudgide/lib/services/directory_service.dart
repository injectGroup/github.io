import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:gudgide/core/constants.dart';

class DirectoryListing {
  const DirectoryListing({
    required this.id,
    required this.name,
    required this.category,
    required this.area,
    required this.blurb,
    this.hub,
    this.corridor,
  });

  final String id;
  final String name;
  final String category;
  final String area;
  final String blurb;
  final String? hub;
  final String? corridor;

  factory DirectoryListing.fromDoc(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>? ?? {};
    return DirectoryListing(
      id: doc.id,
      name: d['name']?.toString() ?? 'Listing',
      category: d['category']?.toString() ?? 'Support',
      area: d['area']?.toString() ?? '',
      blurb: d['blurb']?.toString() ?? d['description']?.toString() ?? '',
      hub: d['hub']?.toString(),
      corridor: d['corridor']?.toString(),
    );
  }
}

/// Firestore-backed Discover directory with local seed fallback.
class DirectoryService {
  DirectoryService({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  static const ukFallback = [
    DirectoryListing(
      id: 'local-wc1-rccg',
      name: 'Community church',
      category: 'Religious',
      area: 'London WC1',
      blurb: 'Sunday services and community welcome for Nigerian diaspora.',
      hub: 'WC1',
      corridor: 'UK',
    ),
    DirectoryListing(
      id: 'local-b1-mfm',
      name: 'Prayer fellowship',
      category: 'Religious',
      area: 'Birmingham B1',
      blurb: 'Prayer meetings and settlement support circles.',
      hub: 'B1',
      corridor: 'UK',
    ),
    DirectoryListing(
      id: 'local-m1-grocery',
      name: 'African grocery',
      category: 'Shops',
      area: 'Manchester M1',
      blurb: 'Staples, spices, and home comforts from West Africa.',
      hub: 'M1',
      corridor: 'UK',
    ),
    DirectoryListing(
      id: 'local-eh1-mosque',
      name: 'Community mosque',
      category: 'Religious',
      area: 'Edinburgh EH1',
      blurb: 'Open prayer times and local integration programmes.',
      hub: 'EH1',
      corridor: 'UK',
    ),
    DirectoryListing(
      id: 'local-cf10-salon',
      name: 'Barber & salon',
      category: 'Services',
      area: 'Cardiff CF10',
      blurb: 'Afro hair specialists serving the diaspora community.',
      hub: 'CF10',
      corridor: 'UK',
    ),
    DirectoryListing(
      id: 'local-ec1-legal',
      name: 'Legal clinic (info)',
      category: 'Support',
      area: 'London EC1',
      blurb: 'General information sessions — not personalised legal advice.',
      hub: 'EC1',
      corridor: 'UK',
    ),
  ];

  static const ngFallback = [
    DirectoryListing(
      id: 'local-ng-visa',
      name: 'UK visa info hub',
      category: 'Support',
      area: 'Lagos',
      blurb: 'Pre-departure briefings with GOV.UK fact sheets.',
      corridor: 'NG',
    ),
    DirectoryListing(
      id: 'local-ng-agency',
      name: 'Travel agency partner desk',
      category: 'Travel',
      area: 'Abuja',
      blurb: 'Flight and document pack coordination.',
      corridor: 'NG',
    ),
    DirectoryListing(
      id: 'local-ng-docs',
      name: 'Document prep centre',
      category: 'Services',
      area: 'Port Harcourt',
      blurb: 'Passport photos, certifications, and checklist support.',
      corridor: 'NG',
    ),
  ];

  /// Why: travel desks are partner listings; hidden in v1 with FeatureFlags.companyListings.
  static bool isPartnerListing(DirectoryListing listing) =>
      listing.category == 'Travel';

  Future<List<DirectoryListing>> loadForCorridor(Corridor corridor) async {
    final want = corridor == Corridor.uk ? 'UK' : 'NG';
    try {
      final snap = await _db.collection('directoryListings').limit(40).get();
      final rows = snap.docs
          .map((d) => DirectoryListing.fromDoc(d))
          .where(
            (l) =>
                (l.corridor ?? want).toUpperCase() == want ||
                (want == 'UK' &&
                    (l.hub == 'WC1' ||
                        l.hub == 'EC1' ||
                        l.hub == 'B1' ||
                        l.hub == 'M1' ||
                        l.hub == 'EH1' ||
                        l.hub == 'CF10')),
          )
          .toList();
      if (rows.isNotEmpty) return rows;
    } catch (_) {
      // Fall through to local seed.
    }
    return corridor == Corridor.uk ? ukFallback : ngFallback;
  }
}
