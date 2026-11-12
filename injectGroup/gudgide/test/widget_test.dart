import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/main.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('shows GudGuide onboarding brand and chat prompt', (tester) async {
    await tester.pumpWidget(GudGuideApp(firebaseReady: false));
    expect(find.text('GudGuide'), findsWidgets);
    expect(find.textContaining('Confirm location'), findsWidgets);
    expect(find.textContaining('Step 1 of 4'), findsOneWidget);
  });

  testWidgets('onboarding advances through pathway choices', (tester) async {
    await tester.pumpWidget(GudGuideApp(firebaseReady: false));
    await tester.tap(find.text('Confirm location: Nigeria'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Which primary UK pathway'), findsOneWidget);

    await tester.tap(find.text('Students'));
    await tester.pumpAndSettle();
    expect(find.textContaining('academic timeline'), findsOneWidget);
  });

  test('identity gate for community chat', () {
    final s = SessionState();
    expect(s.canJoinCommunityChat, isFalse);
    s.setIdentityLevel(100);
    expect(s.canJoinCommunityChat, isTrue);
  });
}
