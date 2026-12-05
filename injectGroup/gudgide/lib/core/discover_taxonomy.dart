import 'package:gudgide/core/icons/gudgide_icons.dart';

/// Near Me category ids stored on `directoryListings.category`.
abstract final class DiscoverNearMeCategory {
  static const faith = 'Faith';
  static const food = 'Food';
  static const personalCare = 'PersonalCare';
  static const community = 'Community';
  static const legal = 'Legal';
  static const health = 'Health';
  static const money = 'Money';
  static const education = 'Education';

  /// Ordered for the Discover bottom submenu.
  static const all = <String>[
    faith,
    food,
    personalCare,
    community,
    legal,
    health,
    money,
    education,
  ];

  static String label(String id) => switch (id) {
        faith => 'Faith',
        food => 'Food',
        personalCare => 'Care',
        community => 'Community',
        legal => 'Legal',
        health => 'Health',
        money => 'Money',
        education => 'Skills',
        // Legacy seeds until re-seeded.
        'Religious' => 'Faith',
        'Shops' => 'Food',
        'Services' => 'Care',
        'Support' => 'Legal',
        'Travel' => 'Travel',
        _ => id,
      };

  static GudgideIcon icon(String id) => switch (id) {
        faith || 'Religious' => GudgideIcon.mosque,
        food || 'Shops' => GudgideIcon.tag,
        personalCare || 'Services' => GudgideIcon.handshake,
        community => GudgideIcon.forum,
        legal || 'Support' => GudgideIcon.supportAgent,
        health => GudgideIcon.health,
        money => GudgideIcon.premium,
        education => GudgideIcon.description,
        'Travel' => GudgideIcon.flightTakeoff,
        _ => GudgideIcon.place,
      };

  /// Map legacy category strings onto the new taxonomy.
  static String normalize(String raw) {
    final v = raw.trim();
    return switch (v) {
      'Religious' => faith,
      'Shops' => food,
      'Services' => personalCare,
      'Support' => legal,
      _ => v,
    };
  }
}

/// Listing layer on `directoryListings.layer`.
abstract final class DiscoverLayer {
  static const nearMe = 'near_me';
  static const essentials = 'essentials';
}

/// Essentials CTA kinds on `directoryListings.action`.
abstract final class DiscoverListingAction {
  static const oiscSearch = 'oisc_search';
  static const tel = 'tel';
  static const maps = 'maps';
  static const journey = 'journey';
  static const url = 'url';
}
