import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/journey/journey_hitl_honesty.dart';

void main() {
  test('irreversible gates need HITL honesty chrome', () {
    expect(journeyTaskNeedsHitlHonesty('s3-learn-visa'), isTrue);
    expect(journeyTaskNeedsHitlHonesty('s2-students-pof'), isTrue);
    expect(journeyTaskNeedsHitlHonesty('s3-flights-book'), isTrue);
    expect(journeyTaskNeedsHitlHonesty('s3-housing-move-in'), isTrue);
    expect(journeyTaskNeedsHitlHonesty('s1-learn-overview'), isFalse);
    expect(
      journeyHitlHonestyBanner(taskId: 's3-learn-visa').toLowerCase(),
      contains('official'),
    );
  });
}
