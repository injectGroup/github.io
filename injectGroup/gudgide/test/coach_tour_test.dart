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
    expect(steps.first.features, isEmpty);
    expect(steps[1].tabIndex, 0);
    expect(steps[1].title, GudgideTourVoice.chatTitle);
    expect(steps[1].features, GudgideTourVoice.chatFeatures);
    expect(steps[2].features, GudgideTourVoice.discoverFeatures);
    expect(steps[3].features, GudgideTourVoice.journeyFeatures);
    expect(steps[4].features, GudgideTourVoice.workspaceFeatures);
    expect(steps[5].tabIndex, 4);
    expect(steps[5].features, GudgideTourVoice.profileFeatures);
    expect(steps[6].targetId, CoachTourStepId.chatComposer);
    expect(steps[6].features, isEmpty);
    expect(steps.last.id, CoachTourStepId.profileHelp);
    expect(steps.last.title, GudgideTourVoice.helpTitle);
    expect(steps.last.body, GudgideTourVoice.helpBody);
    expect(
      GudgideTourVoice.helpBody,
      contains('Complete your profile details to continue'),
    );
    expect(steps.last.features, isEmpty);
  });

  test('menu tour steps highlight key features', () {
    final menuSteps = coachTourSteps()
        .where((s) => s.features.isNotEmpty)
        .toList();
    expect(menuSteps, hasLength(5));
    for (final step in menuSteps) {
      expect(step.features.length, greaterThanOrEqualTo(2));
      expect(step.features.length, lessThanOrEqualTo(4));
      for (final feature in step.features) {
        expect(feature.trim(), isNotEmpty);
        expect(feature.contains('gudgide shell'), isFalse);
      }
    }
    expect(GudgideTourVoice.chatFeatures, contains('@gudgide for guided answers'));
    expect(GudgideTourVoice.discoverFeatures, contains('Near Me amenities by address'));
    expect(GudgideTourVoice.journeyFeatures, contains('Stages and tasks'));
    expect(GudgideTourVoice.workspaceFeatures, contains('Notes and Documents vault'));
    expect(
      GudgideTourVoice.profileFeatures,
      contains('Account → Settings and Help'),
    );
  });

  test('coach card placement stays inside the safe viewport', () {
    const size = Size(390, 844);
    const padding = EdgeInsets.fromLTRB(0, 47, 0, 34);
    // Nav-tab hole near the bottom — same region that clipped Next before.
    const hole = Rect.fromLTWH(12, 760, 70, 56);
    final chat = coachTourSteps()
        .firstWhere((s) => s.id == CoachTourStepId.navChat);
    final placement = resolveCoachCardPlacement(
      size: size,
      padding: padding,
      hole: hole,
      step: chat,
    );

    expect(placement.left, greaterThanOrEqualTo(padding.left + 12 - 0.01));
    expect(
      placement.left + placement.width,
      lessThanOrEqualTo(size.width - padding.right - 12 + 0.01),
    );
    expect(placement.top, greaterThanOrEqualTo(padding.top + 12 - 0.01));
    expect(
      placement.top + placement.maxHeight,
      lessThanOrEqualTo(size.height - padding.bottom - 12 + 0.01),
    );
    expect(
      estimateCoachCardHeight(chat),
      greaterThan(168),
      reason: 'feature bullets need a taller estimate than the old fixed card',
    );
  });

  testWidgets('coach card lays out in a tight maxHeight without overflow', (
    tester,
  ) async {
    final help = coachTourSteps()
        .firstWhere((s) => s.id == CoachTourStepId.profileHelp);
    await tester.pumpWidget(
      MaterialApp(
        theme: GudGideTheme.light(),
        home: Scaffold(
          body: Center(
            child: ConstrainedBox(
              // Why: Help step sat in a strip only a few px taller than content.
              constraints: const BoxConstraints(maxWidth: 360, maxHeight: 168),
              child: Align(
                alignment: Alignment.topCenter,
                child: CoachTooltipCard(
                  step: help,
                  stepIndex: 7,
                  stepCount: 8,
                  onBack: () {},
                  onNext: () {},
                  onSkip: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text(GudgideTourVoice.helpTitle), findsOneWidget);
    expect(find.text(GudgideVoiceChrome.done), findsOneWidget);
    expect(find.text(GudgideVoiceChrome.skip), findsOneWidget);
  });

  test('tour voice stays friendly and non-robotic', () {
    final steps = coachTourSteps();
    final joined = steps
        .map((s) => '${s.title} ${s.body} ${s.features.join(' ')}')
        .join(' ')
        .toLowerCase();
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
