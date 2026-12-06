import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('AppSectionCard uses shared shell chrome', (tester) async {
    late ColorScheme scheme;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2F6F4E)),
          useMaterial3: true,
        ),
        home: Builder(
          builder: (context) {
            scheme = Theme.of(context).colorScheme;
            return const Scaffold(
              body: AppSectionCard(
                title: 'Actions',
                child: Text('body'),
              ),
            );
          },
        ),
      ),
    );

    expect(find.text('Actions'), findsOneWidget);
    expect(find.text('body'), findsOneWidget);

    final material = tester.widget<Material>(
      find
          .descendant(
            of: find.byType(AppSectionCard),
            matching: find.byType(Material),
          )
          .first,
    );
    expect(material.color, scheme.surfaceContainerLowest);
    final shape = material.shape! as RoundedRectangleBorder;
    expect(shape.borderRadius, BorderRadius.circular(16));
  });

  testWidgets('AppSectionCard without title keeps card chrome only', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AppSectionCard(
            child: Text('lounge row'),
          ),
        ),
      ),
    );

    expect(find.text('lounge row'), findsOneWidget);
    expect(find.text('Community Lounge'), findsNothing);
    final material = tester.widget<Material>(
      find
          .descendant(
            of: find.byType(AppSectionCard),
            matching: find.byType(Material),
          )
          .first,
    );
    expect(material.shape, isA<RoundedRectangleBorder>());
  });

  testWidgets('AppSectionCard trailing sits beside the title', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AppSectionCard(
            title: 'How this vault works',
            trailing: IconButton(
              onPressed: () {},
              icon: const Icon(Icons.close),
            ),
            child: const Text('body'),
          ),
        ),
      ),
    );

    expect(find.text('How this vault works'), findsOneWidget);
    expect(find.byIcon(Icons.close), findsOneWidget);
  });

  testWidgets('AppSectionIntro has no card Material chrome', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AppSectionIntro(
            title: 'Overview',
            child: Text('body'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Overview'), findsOneWidget);
    expect(find.text('body'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AppSectionIntro),
        matching: find.byType(Material),
      ),
      findsNothing,
    );
  });

  testWidgets('AppSectionIntro hides after first open', (tester) async {
    const intro = AppSectionIntro(
      title: 'Goals',
      storageKey: 'test_goals_intro',
      child: Text('disclaimer'),
    );

    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: intro)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Goals'), findsOneWidget);
    expect(find.text('disclaimer'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();

    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: intro)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Goals'), findsNothing);
    expect(find.text('disclaimer'), findsNothing);
  });

  testWidgets('AppSectionIntro can stay visible when opted out', (tester) async {
    SharedPreferences.setMockInitialValues({
      '${kAppSectionIntroSeenPrefix}overview': true,
    });

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AppSectionIntro(
            title: 'Overview',
            hideAfterFirstOpen: false,
            child: Text('Stage 2 · Offer'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Overview'), findsOneWidget);
    expect(find.text('Stage 2 · Offer'), findsOneWidget);
  });

  test('Journey and Discover keep actionable AppSectionCard map', () {
    // Why: stop flat-stream layouts / boxing intros from returning without failing CI.
    final journey =
        File('lib/features/journey/journey_screen.dart').readAsStringSync();
    final discover =
        File('lib/features/discover/discover_screen.dart').readAsStringSync();
    final profile =
        File('lib/features/profile/profile_screen.dart').readAsStringSync();

    expect(journey.contains('AppSectionCard'), isTrue);
    expect(journey.contains('AppSectionIntro'), isTrue);
    expect(journey.contains("title: 'Overview'"), isTrue);
    expect(journey.contains("title: 'Actions'"), isTrue);
    // Stages is a full-bleed shell exception — title on background, not AppSectionCard.
    expect(journey.contains("'Stages'"), isTrue);
    expect(
      RegExp(r"AppSectionCard\(\s*title:\s*'Stages'").hasMatch(journey),
      isFalse,
    );
    expect(
      RegExp(r"AppSectionCard\(\s*title:\s*'Overview'").hasMatch(journey),
      isFalse,
    );

    expect(discover.contains('AppSectionCard'), isTrue);
    expect(discover.contains('AppSectionIntro'), isTrue);
    expect(discover.contains('About Near Me'), isTrue);
    expect(discover.contains('About Settlement Essentials'), isTrue);
    expect(discover.contains('SegmentedButton'), isTrue);
    // Listings is a full-bleed shell exception — title on background, not AppSectionCard.
    expect(discover.contains("'Listings'"), isTrue);
    expect(
      RegExp(r"AppSectionCard\(\s*title:\s*'Listings'").hasMatch(discover),
      isFalse,
    );
    expect(discover.contains("title: 'Your location'"), isTrue);
    expect(discover.contains("title: 'Meet & Greet'"), isTrue);
    // Categories are a bottom icon submenu (Admin pattern), not a card.
    expect(
      RegExp(r"AppSectionCard\(\s*title:\s*'Categories'").hasMatch(discover),
      isFalse,
    );
    expect(discover.contains('_DiscoverCategoryBottomBar'), isTrue);
    expect(
      RegExp(r"AppSectionCard\(\s*title:\s*'About Near Me'")
          .hasMatch(discover),
      isFalse,
    );

    expect(profile.contains('AppSectionCard'), isTrue);
    expect(profile.contains('class _ProfileSection'), isFalse);
  });
}
