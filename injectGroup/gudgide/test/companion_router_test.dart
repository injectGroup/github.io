import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/services/companion_router.dart';
import 'package:gudgide/widgets/bot_avatar.dart';

void main() {
  group('CompanionRouter', () {
    test('defaults to general for everyday questions', () {
      expect(
        CompanionRouter.forMessage('Where can I find Nigerian stores nearby?'),
        GuideCompanion.general,
      );
      expect(
        CompanionRouter.forMessage('What is a CAS?'),
        GuideCompanion.general,
      );
      expect(
        CompanionRouter.forMessage('How does the Journey checklist work?'),
        GuideCompanion.general,
      );
    });

    test('routes travel-agency operational topics to agency', () {
      expect(
        CompanionRouter.forMessage('Can you help booking a flight to Heathrow?'),
        GuideCompanion.agency,
      );
      expect(
        CompanionRouter.forMessage('I need a TB test appointment clinic'),
        GuideCompanion.agency,
      );
      expect(
        CompanionRouter.forMessage('Schedule biometrics appointment at VFS'),
        GuideCompanion.agency,
      );
      expect(
        CompanionRouter.forMessage('Do you offer airport pick-up / meet and greet?'),
        GuideCompanion.agency,
      );
      expect(
        CompanionRouter.forMessage('Talk to the travel agency about my itinerary'),
        GuideCompanion.agency,
      );
    });

    test('maps companion to bot shape and author labels', () {
      expect(
        CompanionRouter.shapeFor(GuideCompanion.general),
        BotShape.square,
      );
      expect(
        CompanionRouter.shapeFor(GuideCompanion.agency),
        BotShape.circle,
      );
      expect(
        CompanionRouter.authorLabel(GuideCompanion.general, hitl: false),
        'gudgide AI · General',
      );
      expect(
        CompanionRouter.authorLabel(GuideCompanion.agency, hitl: false),
        'gudgide AI · Agency',
      );
      expect(
        CompanionRouter.authorLabel(GuideCompanion.agency, hitl: true),
        'gudgide AI · Human escalation',
      );
    });
  });
}
