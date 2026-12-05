import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/core/user_profile.dart';
import 'package:gudgide/core/gudgide_voice.dart';
import 'package:gudgide/features/coach_marks/coach_tour.dart';
import 'package:gudgide/features/coach_marks/coach_tooltip_card.dart';
import 'package:gudgide/features/coach_marks/coach_tour_steps.dart';

void main() {
  test('coachTourSteps covers welcome, five nav tabs, chat, profile help', () {
    final steps = coachTourSteps();
    expect(steps, hasLength(8));
    expect(steps.first.id, CoachTourStepId.welcome);
    expect(steps.first.title, GudgideTourVoice.welcomeTitle);
    expect(steps.first.body, GudgideTourVoice.welcomeBody);
    expect(steps.first.targetId, isNull);
    expect(steps[1].tabIndex, 0);
    expect(steps[1].title, GudgideTourVoice.chatTitle);
    expect(steps[5].tabIndex, 4);
    expect(steps[6].targetId, CoachTourStepId.chatComposer);
    expect(steps.last.id, CoachTourStepId.profileHelp);
    expect(steps.last.title, GudgideTourVoice.helpTitle);
  });

  test('tour voice stays friendly and non-robotic', () {
    final steps = coachTourSteps();
    final joined = steps.map((s) => '${s.title} ${s.body}').join(' ').toLowerCase();
    expect(joined.contains('gudgide shell'), isFalse);
    expect(joined.contains('tailored to your corridor'), isFalse);
    expect(joined.contains('directory listings'), isFalse);
    expect(GudgideTourVoice.welcomeTitle.contains('👋'), isTrue);
    expect(GudgideVoiceChrome.done, 'Got it');
  });

  test('shellTourComplete round-trips through Firestore map', () {
    final profile = UserProfile(shellTourComplete: true);
    final map = profile.toFirestore();
    expect(map['shellTourComplete'], isTrue);
    final loaded = UserProfile.fromFirestore(Map<String, dynamic>.from(map));
    expect(loaded.shellTourComplete, isTrue);
    expect(UserProfile.fromFirestore({}).shellTourComplete, isFalse);
  });

  test('SessionState.markShellTourComplete updates profile flag', () {
    final session = SessionState();
    expect(session.shellTourComplete, isFalse);
    session.markShellTourComplete();
    expect(session.shellTourComplete, isTrue);
    expect(session.profile.shellTourComplete, isTrue);
  });

  testWidgets('Skip finishes tour and sets shellTourComplete', (tester) async {
    final session = SessionState();
    late CoachTourController tour;
    var selectedTab = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: GudGideTheme.light(),
        home: Builder(
          builder: (context) {
            tour = CoachTourController(
              session: session,
              onSelectTab: (i) => selectedTab = i,
              navDestinationCount: () => 5,
              persistOnComplete: false,
            );
            return Scaffold(
              body: Stack(
                children: [
                  const Center(child: Text('shell')),
                  ListenableBuilder(
                    listenable: tour,
                    builder: (context, _) =>
                        CoachTourOverlay(controller: tour),
                  ),
                ],
              ),
              bottomNavigationBar: NavigationBar(
                key: CoachTourTargets.navBar,
                selectedIndex: selectedTab,
                onDestinationSelected: (_) {},
                destinations: const [
                  NavigationDestination(
                    icon: AppIcon(GudgideIcon.navChat),
                    label: 'Chat',
                  ),
                  NavigationDestination(
                    icon: AppIcon(GudgideIcon.navDiscover),
                    label: 'Discover',
                  ),
                  NavigationDestination(
                    icon: AppIcon(GudgideIcon.navJourney),
                    label: 'Journey',
                  ),
                  NavigationDestination(
                    icon: AppIcon(GudgideIcon.navWorkspace),
                    label: 'Workspace',
                  ),
                  NavigationDestination(
                    icon: AppIcon(GudgideIcon.navProfile),
                    label: 'Profile',
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );

    tour.start(force: true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text(GudgideTourVoice.welcomeTitle), findsOneWidget);
    expect(find.text(GudgideVoiceChrome.skip), findsOneWidget);
    expect(find.text(GudgideVoiceChrome.next), findsOneWidget);

    await tester.tap(find.text(GudgideVoiceChrome.skip));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(tour.isActive, isFalse);
    expect(session.shellTourComplete, isTrue);
    expect(find.text(GudgideTourVoice.welcomeTitle), findsNothing);
    // Why: scrim must not linger after Skip (post-onboarding stuck overlay).
    expect(find.byType(CoachTooltipCard), findsNothing);
    expect(find.text('shell'), findsOneWidget);
  });

  testWidgets('tour tooltip stays visible above shell after start', (tester) async {
    final session = SessionState();
    late CoachTourController tour;

    await tester.pumpWidget(
      MaterialApp(
        theme: GudGideTheme.light(),
        home: Builder(
          builder: (context) {
            tour = CoachTourController(
              session: session,
              onSelectTab: (_) {},
              navDestinationCount: () => 5,
              persistOnComplete: false,
            );
            return Scaffold(
              body: Stack(
                fit: StackFit.expand,
                children: [
                  const ColoredBox(color: Color(0xFFF5F0E8)),
                  ListenableBuilder(
                    listenable: tour,
                    builder: (context, _) =>
                        CoachTourOverlay(controller: tour),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );

    tour.start(force: true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text(GudgideTourVoice.welcomeTitle), findsOneWidget);
    expect(find.text(GudgideVoiceChrome.skip), findsOneWidget);
    await tester.ensureVisible(find.text(GudgideVoiceChrome.skip));
    await tester.tap(find.text(GudgideVoiceChrome.skip));
    await tester.pumpAndSettle();

    expect(tour.isActive, isFalse);
    expect(find.text(GudgideTourVoice.welcomeTitle), findsNothing);
  });

  testWidgets('reduced motion still shows Next without throwing', (tester) async {
    final session = SessionState();
    late CoachTourController tour;

    await tester.pumpWidget(
      MaterialApp(
        theme: GudGideTheme.light(),
        builder: (context, child) {
          final mq = MediaQuery.of(context);
          return MediaQuery(
            data: mq.copyWith(disableAnimations: true),
            child: child!,
          );
        },
        home: Builder(
          builder: (context) {
            tour = CoachTourController(
              session: session,
              onSelectTab: (_) {},
              navDestinationCount: () => 5,
              persistOnComplete: false,
            );
            return Scaffold(
              body: Stack(
                children: [
                  ListenableBuilder(
                    listenable: tour,
                    builder: (context, _) =>
                        CoachTourOverlay(controller: tour),
                  ),
                ],
              ),
              bottomNavigationBar: NavigationBar(
                key: CoachTourTargets.navBar,
                selectedIndex: 0,
                destinations: const [
                  NavigationDestination(
                    icon: AppIcon(GudgideIcon.navChat),
                    label: 'Chat',
                  ),
                  NavigationDestination(
                    icon: AppIcon(GudgideIcon.navDiscover),
                    label: 'Discover',
                  ),
                  NavigationDestination(
                    icon: AppIcon(GudgideIcon.navJourney),
                    label: 'Journey',
                  ),
                  NavigationDestination(
                    icon: AppIcon(GudgideIcon.navWorkspace),
                    label: 'Workspace',
                  ),
                  NavigationDestination(
                    icon: AppIcon(GudgideIcon.navProfile),
                    label: 'Profile',
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );

    tour.start(force: true);
    await tester.pump();
    expect(find.text(GudgideTourVoice.welcomeTitle), findsOneWidget);
    await tester.tap(find.text(GudgideVoiceChrome.next));
    await tester.pump();
    expect(find.text(GudgideTourVoice.chatTitle), findsOneWidget);
    expect(tour.stepIndex, 1);
  });
}
