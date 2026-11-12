import 'package:flutter/material.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/widgets/bot_avatar.dart';
import 'package:gudgide/widgets/legal_footer.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.session});

  final SessionState session;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int step = 0;
  Corridor corridor = Corridor.nigeria;
  MigrationPathway? pathway;
  String? readiness;
  final typing = TextEditingController();
  bool lookingDown = false;

  List<String> get readinessOptions {
    switch (pathway) {
      case MigrationPathway.students:
        return const [
          'Exploring universities & courses',
          'Submitted application / awaiting offer',
          'Holding offer / awaiting CAS',
          'CAS received / preparing Student Visa',
          'Visa approved / preparing arrival',
        ];
      case MigrationPathway.workers:
        return const [
          'Searching licensed sponsor employers',
          'Interviewing / awaiting offer',
          'Offer received / waiting for CoS',
          'CoS assigned / gathering visa docs',
          'Visa approved / booking travel',
        ];
      default:
        return const [
          'Understanding eligibility & finances',
          'Preparing documents & TB test',
          'Visa submitted / awaiting decision',
          'Visa granted / pre-departure guidance',
        ];
    }
  }

  @override
  void dispose() {
    typing.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
                children: [
                  Text(
                    GudGuideLegal.brand,
                    style: Theme.of(context).textTheme.headlineLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Your AI migration companion for Nigeria ↔ UK.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 24),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      BotAvatar(
                        shape: step >= 3 ? BotShape.circle : BotShape.square,
                        lookingDown: lookingDown,
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: _bubble()),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ..._options(),
                ],
              ),
            ),
            const LegalFooter(),
          ],
        ),
      ),
    );
  }

  Widget _bubble() {
    final text = switch (step) {
      0 =>
        'We noticed you may be connecting from Nigeria. Confirm your location so we ask the right questions.',
      1 =>
        'Welcome. I am your AI Migration Companion. Which primary UK pathway are you planning?',
      2 => pathway == MigrationPathway.students
          ? 'Where are you in your academic timeline?'
          : pathway == MigrationPathway.workers
              ? 'Where are you in your employment journey?'
              : 'What is your primary next step?',
      _ =>
        'Handing you to the Travel Agent for your Journey milestones. You can also use Chat and Discover after identity checks.',
    };
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
    );
  }

  List<Widget> _options() {
    if (step == 0) {
      return [
        FilledButton(
          onPressed: () => setState(() {
            corridor = Corridor.nigeria;
            step = 1;
          }),
          child: const Text('Confirm location: Nigeria'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () => setState(() {
            corridor = Corridor.uk;
            step = 1;
          }),
          child: const Text('Update location: United Kingdom'),
        ),
      ];
    }
    if (step == 1) {
      return MigrationPathway.values
          .map(
            (p) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: OutlinedButton(
                onPressed: () => setState(() {
                  pathway = p;
                  step = 2;
                }),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(p.label),
                ),
              ),
            ),
          )
          .toList();
    }
    if (step == 2) {
      return readinessOptions
          .map(
            (r) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: OutlinedButton(
                onPressed: () {
                  setState(() {
                    readiness = r;
                    step = 3;
                  });
                },
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(r),
                ),
              ),
            ),
          )
          .toList();
    }
    return [
      FilledButton(
        onPressed: () {
          widget.session.completeOnboarding(
            corridor: corridor,
            pathway: pathway!,
            readinessStage: readiness!,
          );
        },
        child: const Text('Continue to GudGuide'),
      ),
    ];
  }
}
