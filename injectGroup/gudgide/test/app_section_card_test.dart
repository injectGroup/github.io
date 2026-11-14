import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/widgets/app_section_card.dart';

void main() {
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
                title: 'Overview',
                child: Text('body'),
              ),
            );
          },
        ),
      ),
    );

    expect(find.text('Overview'), findsOneWidget);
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

  test('Journey and Discover keep AppSectionCard section map', () {
    // Why: stop flat-stream layouts from returning without failing CI.
    final journey =
        File('lib/features/journey/journey_screen.dart').readAsStringSync();
    final discover =
        File('lib/features/discover/discover_screen.dart').readAsStringSync();
    final profile =
        File('lib/features/profile/profile_screen.dart').readAsStringSync();

    expect(journey.contains('AppSectionCard'), isTrue);
    expect(journey.contains("title: 'Overview'"), isTrue);
    expect(journey.contains("title: 'Actions'"), isTrue);
    expect(journey.contains("title: 'Stages'"), isTrue);

    expect(discover.contains('AppSectionCard'), isTrue);
    expect(discover.contains("title: 'About this directory'"), isTrue);
    expect(discover.contains("title: 'Listings'"), isTrue);
    expect(discover.contains("title: 'Meet & Greet'"), isTrue);
    expect(discover.contains("title: 'Categories'"), isTrue);

    expect(profile.contains('AppSectionCard'), isTrue);
    expect(profile.contains('class _ProfileSection'), isFalse);
  });
}
