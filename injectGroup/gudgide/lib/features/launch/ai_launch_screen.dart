import 'package:flutter/material.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/services/bot_sentiment.dart';
import 'package:gudgide/widgets/bot_avatar.dart';
import 'package:gudgide/widgets/bot_presence.dart';
import 'package:gudgide/widgets/brand_mark.dart';
import 'package:gudgide/widgets/legal_footer.dart';

/// Cold-start AI identity screen before onboarding.
///
/// Why: first paint must read as an AI app — General companion + plain-language
/// AI copy — without renaming the product mark to “Gudgide AI”.
class AiLaunchScreen extends StatefulWidget {
  const AiLaunchScreen({
    super.key,
    required this.onContinue,
  });

  final VoidCallback onContinue;

  @override
  State<AiLaunchScreen> createState() => _AiLaunchScreenState();
}

class _AiLaunchScreenState extends State<AiLaunchScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _motionBound = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_motionBound) return;
    _motionBound = true;
    // Why: defer mood — notifying BotPresence during build asserts.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      BotPresence.maybeOf(context)?.setMood(BotMood.happy);
    });
    if (!MediaQuery.disableAnimationsOf(context)) {
      _controller.forward();
    } else {
      _controller.value = 1;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    final fade = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    final slide = Tween<Offset>(
      begin: reduceMotion ? Offset.zero : const Offset(0, 0.06),
      end: Offset.zero,
    ).animate(fade);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 28, 24, 0),
              child: GudGideBrandMark(
                logoSize: 40,
                subtitle: GudGideLegal.brandCaption,
              ),
            ),
            Expanded(
              child: FadeTransition(
                opacity: fade,
                child: SlideTransition(
                  position: slide,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 32, 24, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: _GeneralAiHero(reduceMotion: reduceMotion),
                        ),
                        const SizedBox(height: 28),
                        Text(
                          'Meet your AI guide',
                          textAlign: TextAlign.center,
                          style: textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          GudGideLegal.aiTagline,
                          textAlign: TextAlign.center,
                          style: textTheme.bodyLarge?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          'I’m gudgide General — your AI companion for Nigeria ↔ UK '
                          'travel, settlement, and everyday questions. Clear next '
                          'steps, not guesswork.',
                          textAlign: TextAlign.center,
                          style: textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            // Why: keep the CTA outside the fade so it stays hittable immediately
            // (and in widget tests before the intro animation settles).
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton(
                    onPressed: widget.onContinue,
                    child: const Text('Continue with AI guide'),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'You can skip the intro on the next screen.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const LegalFooter(),
          ],
        ),
      ),
    );
  }
}

class _GeneralAiHero extends StatefulWidget {
  const _GeneralAiHero({required this.reduceMotion});

  final bool reduceMotion;

  @override
  State<_GeneralAiHero> createState() => _GeneralAiHeroState();
}

class _GeneralAiHeroState extends State<_GeneralAiHero>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    if (!widget.reduceMotion) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant _GeneralAiHero oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.reduceMotion && _pulse.isAnimating) {
      _pulse.stop();
      _pulse.value = 0;
    } else if (!widget.reduceMotion && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bot = Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.55),
        shape: BoxShape.circle,
        border: Border.all(
          color: GudGideTheme.botFill(Theme.of(context).brightness)
              .withValues(alpha: 0.35),
        ),
      ),
      child: const BotAvatar(
        shape: BotShape.square,
        size: 96,
        animate: true,
        mood: BotMood.happy,
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.reduceMotion)
          bot
        else
          AnimatedBuilder(
            animation: _pulse,
            builder: (context, child) {
              return Transform.scale(
                scale: 1.0 + (_pulse.value * 0.04),
                child: child,
              );
            },
            child: bot,
          ),
        const SizedBox(height: 14),
        Text(
          'gudgide · General AI',
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: scheme.primary,
              ),
        ),
      ],
    );
  }
}
