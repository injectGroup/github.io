import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/app_nav_catalog.dart';
import 'package:gudgide/core/feature_flags.dart';
import 'package:gudgide/services/directory_service.dart';

void main() {
  test('catalog covers every member menu with unique ids', () {
    expect(AppNavCatalog.ids.toSet().length, AppNavCatalog.ids.length);
    expect(
      AppNavCatalog.menus,
      [
        'Chat',
        'Discover',
        'Journey',
        'Workspace',
        'Profile',
        'Settings',
        'Plan',
        'Help',
      ],
    );
    for (final id in [
      'chat.home',
      'discover.listings',
      'journey.stages',
      'workspace.notes',
      'profile.identity',
      'profile.notifications',
      'settings.guide',
      'plan.home',
      'help.home',
    ]) {
      expect(AppNavCatalog.byId(id), isNotNull, reason: id);
      final e = AppNavCatalog.byId(id)!;
      expect(e.whyItExists.trim(), isNotEmpty);
      expect(e.howToUse.trim(), isNotEmpty);
    }
  });

  test('British English spelling appears in tutorial copy', () {
    final blob = AppNavCatalog.all
        .map((e) => '${e.whyItExists} ${e.howToUse} ${e.tip ?? ''}')
        .join(' ');
    expect(blob.contains('personalised'), isTrue);
    expect(blob.toLowerCase().contains('personalized'), isFalse);
  });

  test('advisor entries stay hidden while FeatureFlags.advisors is off', () {
    expect(AppNavCatalog.byId('plan.advisor'), isNull);
    final blob = AppNavCatalog.all
        .map((e) => '${e.whyItExists} ${e.howToUse} ${e.tip ?? ''}')
        .join(' ')
        .toLowerCase();
    expect(blob.contains('book an adviser'), isFalse);
    expect(blob.contains('adviser booking'), isFalse);
  });

  test('Meet & Greet and partner desks stay hidden while companies are off', () {
    expect(FeatureFlags.companyListings, isFalse);
    expect(AppNavCatalog.byId('discover.meet_greet'), isNull);
    final travelDesk = DirectoryService.ngFallback
        .firstWhere((l) => DirectoryService.isPartnerListing(l));
    expect(travelDesk.blurb.toLowerCase().contains('booking later'), isFalse);
    expect(
      DirectoryService.ukFallback.any(DirectoryService.isPartnerListing),
      isFalse,
    );
  });

  test('asGuideMaps filters by menu topic', () {
    final chat = AppNavCatalog.asGuideMaps(menu: 'chat');
    expect(chat, isNotEmpty);
    expect(chat.every((m) => m['menu'] == 'Chat'), isTrue);
  });
}
