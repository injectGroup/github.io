import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/public_profile.dart';
import 'package:gudgide/services/public_profile_service.dart';
import 'package:gudgide/services/reputation_scoring.dart';

void main() {
  group('PublicProfile.fromFirestore', () {
    test('reads the server projection', () {
      final profile = PublicProfile.fromFirestore({
        'displayName': 'Ada Okafor',
        'photoUrl': 'https://example.com/ada.jpg',
        'level': 6,
        'tier': 'silver',
        'trustScore': 72.5,
        'points': 130,
        'helpfulCount': 40,
        'helpedMembersEstimate': 30,
        'hoursSavedEstimate': 10,
        'aiAuditedCount': 12,
        'aiAccuracyPercent': 75,
        'pinnedBadgeIds': ['Visa Veteran', 'housing_sage'],
        'topBadgeId': 'Visa Veteran',
      })!;
      expect(profile.displayName, 'Ada Okafor');
      expect(profile.tier, ReputationTier.silver);
      expect(profile.trustScore, 72.5);
      expect(profile.points, 130);
      expect(profile.aiAccuracyPercent, 75);
      expect(profile.pinnedBadgeIds, ['Visa Veteran', 'housing_sage']);
      expect(profile.topBadgeId, 'Visa Veteran');
    });

    test('has no card when the document is missing', () {
      expect(PublicProfile.fromFirestore(null), isNull);
    });

    test('tolerates a sparse or malformed document', () {
      final profile = PublicProfile.fromFirestore({
        'displayName': '  ',
        'tier': 'emperor',
        'pinnedBadgeIds': ['ok', 7, null],
      })!;
      expect(profile.displayName, 'Member');
      expect(profile.tier, ReputationTier.member);
      expect(profile.level, 1);
      expect(profile.trustScore, 50);
      expect(profile.pinnedBadgeIds, ['ok']);
    });
  });

  group('PublicProfileService', () {
    test('caches a read until the TTL passes', () async {
      var reads = 0;
      var clock = DateTime(2026, 1, 1);
      final service = PublicProfileService(
        readDoc: (uid) async {
          reads += 1;
          return {'displayName': 'Ada $uid'};
        },
        now: () => clock,
      );

      expect((await service.fetch('u1'))!.displayName, 'Ada u1');
      await service.fetch('u1');
      expect(reads, 1);

      clock = clock.add(PublicProfileService.cacheTtl);
      await service.fetch('u1');
      expect(reads, 2);
    });

    test('caches "no card" so a missing profile is not re-read', () async {
      var reads = 0;
      final service = PublicProfileService(
        readDoc: (_) async {
          reads += 1;
          return null;
        },
      );
      expect(await service.fetch('gone'), isNull);
      expect(await service.fetch('gone'), isNull);
      expect(reads, 1);
    });

    test('returns null on a read failure and retries next time', () async {
      var reads = 0;
      final service = PublicProfileService(
        readDoc: (_) async {
          reads += 1;
          if (reads == 1) {
            throw FirebaseException(
              plugin: 'cloud_firestore',
              code: 'permission-denied',
            );
          }
          return {'displayName': 'Ada'};
        },
      );
      expect(await service.fetch('u1'), isNull);
      expect((await service.fetch('u1'))!.displayName, 'Ada');
      expect(reads, 2);
    });

    test('invalidate busts cache across instances', () async {
      var reads = 0;
      final a = PublicProfileService(
        readDoc: (_) async {
          reads += 1;
          return {'displayName': 'Ada $reads'};
        },
      );
      final b = PublicProfileService(
        readDoc: (_) async {
          reads += 1;
          return {'displayName': 'Ada $reads'};
        },
      );
      expect((await a.fetch('shared'))!.displayName, 'Ada 1');
      expect((await a.fetch('shared'))!.displayName, 'Ada 1');
      PublicProfileService.invalidate('shared');
      expect((await b.fetch('shared'))!.displayName, 'Ada 2');
      expect(reads, 2);
    });
  });
}
