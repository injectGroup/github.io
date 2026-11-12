import 'package:flutter/material.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/core/theme_controller.dart';
import 'package:gudgide/widgets/bot_avatar.dart';
import 'package:gudgide/widgets/legal_footer.dart';

class _ChatTurn {
  const _ChatTurn({required this.fromAi, required this.text});

  final bool fromAi;
  final String text;
}

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.session,
    required this.themeController,
  });

  final SessionState session;
  final ThemeController themeController;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const _totalSteps = 4;

  int step = 0;
  Corridor corridor = Corridor.nigeria;
  MigrationPathway? pathway;
  String? readiness;
  final typing = TextEditingController();
  final scrollController = ScrollController();
  final messages = <_ChatTurn>[];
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
  void initState() {
    super.initState();
    messages.add(
      const _ChatTurn(
        fromAi: true,
        text:
            'We noticed you may be connecting from Nigeria. Confirm your location so we ask the right questions.',
      ),
    );
    typing.addListener(() {
      final next = typing.text.isNotEmpty;
      if (next != lookingDown) setState(() => lookingDown = next);
    });
  }

  @override
  void dispose() {
    typing.dispose();
    scrollController.dispose();
    super.dispose();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!scrollController.hasClients) return;
      scrollController.animateTo(
        scrollController.position.maxScrollExtent,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 280),
        curve: Curves.easeOut,
      );
    });
  }

  void _pushUser(String text) {
    setState(() {
      messages.add(_ChatTurn(fromAi: false, text: text));
    });
    _scrollToEnd();
  }

  void _pushAi(String text) {
    setState(() {
      messages.add(_ChatTurn(fromAi: true, text: text));
    });
    _scrollToEnd();
  }

  String get _aiPromptForStep => switch (step) {
        1 =>
          'Welcome. I am your AI Migration Companion. Which primary UK pathway are you planning?',
        2 => pathway == MigrationPathway.students
            ? 'Where are you in your academic timeline?'
            : pathway == MigrationPathway.workers
                ? 'Where are you in your employment journey?'
                : 'What is your primary next step?',
        3 =>
          'Handing you to the Travel Agent for your Journey milestones. You can also use Chat and Discover after identity checks.',
        _ =>
          'We noticed you may be connecting from Nigeria. Confirm your location so we ask the right questions.',
      };

  void _chooseLocation(Corridor value, String label) {
    _pushUser(label);
    setState(() {
      corridor = value;
      step = 1;
    });
    _pushAi(_aiPromptForStep);
  }

  void _choosePathway(MigrationPathway value) {
    _pushUser(value.label);
    setState(() {
      pathway = value;
      step = 2;
    });
    _pushAi(_aiPromptForStep);
  }

  void _chooseReadiness(String value) {
    _pushUser(value);
    setState(() {
      readiness = value;
      step = 3;
    });
    _pushAi(_aiPromptForStep);
  }

  Future<void> _sendFreeText() async {
    final text = typing.text.trim();
    if (text.isEmpty || step != 0) return;
    _pushUser(text);
    typing.clear();
    setState(() => lookingDown = false);
    _pushAi(
      'Thanks — I will keep that in mind. Please confirm Nigeria or United Kingdom with the buttons below so we route you correctly.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final progress = ((step + 1) / _totalSteps).clamp(0.0, 1.0);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 4, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          GudGuideLegal.brand,
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'AI migration companion · Nigeria ↔ UK',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  ListenableBuilder(
                    listenable: widget.themeController,
                    builder: (context, _) {
                      return IconButton(
                        tooltip:
                            'Appearance: ${widget.themeController.label}',
                        onPressed: widget.themeController.cycle,
                        icon: Icon(widget.themeController.icon),
                      );
                    },
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Step ${step + 1} of $_totalSteps',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 6,
                      backgroundColor: scheme.outline.withValues(alpha: 0.25),
                      color: scheme.primary,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                controller: scrollController,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                itemCount: messages.length,
                itemBuilder: (context, i) {
                  final m = messages[i];
                  return _ChatBubble(
                    turn: m,
                    lookingDown: lookingDown && i == messages.length - 1,
                    shape: step >= 3 ? BotShape.circle : BotShape.square,
                  );
                },
              ),
            ),
            // Why: pathway/readiness lists are tall — cap + scroll so chat stays visible.
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.38,
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (step == 0) ...[
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: typing,
                              textInputAction: TextInputAction.send,
                              onSubmitted: (_) => _sendFreeText(),
                              decoration: const InputDecoration(
                                hintText: 'Optional note for your companion…',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.filled(
                            onPressed: _sendFreeText,
                            icon: const Icon(Icons.send),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                    ],
                    ..._options(),
                  ],
                ),
              ),
            ),
            const LegalFooter(),
          ],
        ),
      ),
    );
  }

  List<Widget> _options() {
    if (step == 0) {
      return [
        FilledButton(
          onPressed: () => _chooseLocation(
            Corridor.nigeria,
            'Confirm location: Nigeria',
          ),
          child: const Text('Confirm location: Nigeria'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () => _chooseLocation(
            Corridor.uk,
            'Update location: United Kingdom',
          ),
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
                onPressed: () => _choosePathway(p),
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
                onPressed: () => _chooseReadiness(r),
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

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({
    required this.turn,
    required this.lookingDown,
    required this.shape,
  });

  final _ChatTurn turn;
  final bool lookingDown;
  final BotShape shape;

  @override
  Widget build(BuildContext context) {
    final chat = GudGuideChatColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final isAi = turn.fromAi;

    final bubble = Container(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.sizeOf(context).width * 0.78,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isAi ? chat.aiBubble : chat.userBubble,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(14),
          topRight: const Radius.circular(14),
          bottomLeft: Radius.circular(isAi ? 4 : 14),
          bottomRight: Radius.circular(isAi ? 14 : 4),
        ),
        border: Border.all(
          color: scheme.outline.withValues(alpha: isAi ? 0.2 : 0.12),
        ),
      ),
      child: Text(
        turn.text,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: isAi
                  ? scheme.onSurface
                  : (Theme.of(context).brightness == Brightness.dark
                      ? scheme.onPrimary
                      : scheme.onSurface),
            ),
      ),
    );

    if (!isAi) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Align(alignment: Alignment.centerRight, child: bubble),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          BotAvatar(shape: shape, lookingDown: lookingDown, size: 44),
          const SizedBox(width: 10),
          Flexible(child: bubble),
        ],
      ),
    );
  }
}
