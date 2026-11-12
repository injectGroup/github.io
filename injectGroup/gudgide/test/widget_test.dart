import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/main.dart';

void main() {
  testWidgets('shows GudGuide onboarding brand', (tester) async {
    await tester.pumpWidget(GudGuideApp(firebaseReady: false));
    expect(find.text('GudGuide'), findsWidgets);
    expect(find.textContaining('Confirm location'), findsOneWidget);
  });

  test('identity gate for community chat', () {
    final s = SessionState();
    expect(s.canJoinCommunityChat, isFalse);
    s.setIdentityLevel(100);
    expect(s.canJoinCommunityChat, isTrue);
  });
}
