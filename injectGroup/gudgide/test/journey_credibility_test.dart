import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/services/moderation.dart';

void main() {
  test('mentorship offer detection', () {
    expect(
      ModerationService.looksLikeMentorshipOffer('I can mentor you on visas'),
      isTrue,
    );
    expect(
      ModerationService.looksLikeMentorshipOffer('How long is the Student Visa?'),
      isFalse,
    );
  });

  test('canOfferMentorship requires credibility and identity', () {
    final s = SessionState();
    s.setIdentityLevel(100);
    expect(s.canOfferMentorship, isFalse);

    final progress = JourneyProgress(
      badges: ['Trailblazer'],
      stageStatus: {
        'stage-1': JourneyStageUiStatus.completed,
      },
    );
    s.applyJourneyProgress(progress);
    expect(s.canOfferMentorship, isTrue);

    s.applyJourneyProgress(
      JourneyProgress(
        stageStatus: {
          'stage-1': JourneyStageUiStatus.skippedUnverified,
        },
      ),
    );
    expect(s.canOfferMentorship, isFalse);
  });
}
