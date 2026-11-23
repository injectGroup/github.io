import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/customer_menu_stats.dart';

void main() {
  group('CustomerMenuStatsBuilder', () {
    test('builds five shell menus with submenu sections', () {
      final menus = CustomerMenuStatsBuilder.fromPayload(
        menus: {
          'chat': {
            'openFlags': 1,
            'openEscalations': 2,
            'reputationPoints': 40,
            'trustScore': 88,
            'level': 3,
            'tier': 'silver',
            'helpfulCount': 4,
            'aiVerifiedCount': 2,
          },
          'discover': {'savedListings': 3, 'nearMeAnchor': true},
          'journey': {
            'activeStageId': 'stage-2',
            'pathway': 'student',
            'readinessStage': 'planning',
            'completedStages': 1,
            'activeStages': 1,
            'badgeCount': 2,
            'taskCount': 5,
            'relocationGapCount': 3,
          },
          'workspace': {
            'streak': 4,
            'fallingBehind': false,
            'notesCount': 2,
            'documentsCount': 1,
            'goalsCount': 1,
          },
          'profile': {
            'identityLevel': 80,
            'planTier': 'plus',
            'corridor': 'uk',
            'emailVerified': true,
            'banned': false,
            'banStrikes': 0,
            'accountStatus': 'active',
            'openFeedback': 1,
            'phoneOnFile': true,
            'addressOnFile': false,
            'idDocOnFile': true,
            'photoOnFile': false,
            'shellTourComplete': true,
          },
        },
        openFlags: 0,
        openEscalations: 0,
        openFeedback: 0,
        workspaceStreak: 0,
        workspaceFallingBehind: false,
        reputationPoints: 0,
        identityLevel: 0,
        planTier: 'free',
        corridor: '',
        journeyActiveStageId: '',
        journeyPathway: '',
        journeyReadiness: '',
        relocationGapCount: 0,
        emailVerified: false,
        banStrikes: 0,
        banned: false,
        accountStatus: '',
      );

      expect(menus.map((m) => m.id).toList(), [
        'chat',
        'discover',
        'journey',
        'workspace',
        'profile',
      ]);
      expect(menus[0].headline, '3 open');
      expect(menus[1].headline, '3 saved');
      expect(menus[2].headline, '1 stages');
      expect(menus[3].headline, '4 streak');
      expect(menus[4].headline, '80%');
      expect(menus[4].detail, contains('Plus'));
      expect(
        menus[4].subStats.any(
          (s) => s.section == 'On file (anonymised)' && s.label == 'Phone',
        ),
        isTrue,
      );
      expect(
        menus[0].subStats.any((s) => s.section == 'Safety'),
        isTrue,
      );
    });

    test('falls back to legacy scalars when menus map empty', () {
      final menus = CustomerMenuStatsBuilder.fromPayload(
        menus: const {},
        openFlags: 0,
        openEscalations: 0,
        openFeedback: 2,
        workspaceStreak: 1,
        workspaceFallingBehind: true,
        reputationPoints: 10,
        identityLevel: 50,
        planTier: 'free',
        corridor: 'nigeria',
        journeyActiveStageId: 's1',
        journeyPathway: 'work',
        journeyReadiness: 'arrived',
        relocationGapCount: 0,
        emailVerified: true,
        banStrikes: 1,
        banned: false,
        accountStatus: 'active',
      );
      expect(menus.length, 5);
      expect(menus[0].headline, '10 pts');
      expect(menus[3].detail, 'Falling behind');
      expect(menus[4].headline, '50%');
      expect(menus[2].headline, 's1');
    });
  });
}
