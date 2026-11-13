import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/services/bot_sentiment.dart';
import 'package:gudgide/widgets/bot_avatar.dart';
import 'package:gudgide/widgets/bot_presence.dart';
import 'package:gudgide/widgets/brand_mark.dart';
import 'package:gudgide/widgets/legal_footer.dart';

/// Cold-start AI identity screen before onboarding.
///
/// Why: first paint must read as a diaspora companion — living square bot +
/// plain-language copy — without a product-line label or decorative ring.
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
    // Neutral by default; the hero smiles locally once in a while.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      BotPresence.maybeOf(context)?.setMood(BotMood.neutral);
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
                          'Your AI companion for the diaspora',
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
                          'Hello! I am your AI companion for Nigeria UK travel, '
                          'settlement, and community. Our team also provide you '
                          'expertise guidance, clear next steps, no guess work.',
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
  final _rng = math.Random();
  Timer? _smileTimer;
  BotMood _mood = BotMood.neutral;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    if (!widget.reduceMotion) {
      _pulse.repeat(reverse: true);
      _scheduleSmile();
    }
  }

  @override
  void didUpdateWidget(covariant _GeneralAiHero oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.reduceMotion && _pulse.isAnimating) {
      _pulse.stop();
      _pulse.value = 0;
      _smileTimer?.cancel();
      _smileTimer = null;
      if (_mood != BotMood.neutral) {
        setState(() => _mood = BotMood.neutral);
      }
    } else if (!widget.reduceMotion && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
      _scheduleSmile();
    }
  }

  /// Why: launch-only life — blink lives in [BotAvatar]; smile is occasional
  /// here so other screens keep mood-driven mouths without a smile timer.
  void _scheduleSmile() {
    _smileTimer?.cancel();
    if (widget.reduceMotion) return;
    _smileTimer = Timer(
      Duration(milliseconds: 4500 + _rng.nextInt(5500)),
      () {
        if (!mounted || widget.reduceMotion) return;
        setState(() => _mood = BotMood.happy);
        _smileTimer = Timer(const Duration(milliseconds: 1600), () {
          if (!mounted) return;
          setState(() => _mood = BotMood.neutral);
          _scheduleSmile();
        });
      },
    );
  }

  @override
  void dispose() {
    _smileTimer?.cancel();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Why: no circular halo — the square companion stands alone on launch.
    final bot = BotAvatar(
      shape: BotShape.square,
      size: 96,
      animate: true,
      mood: _mood,
    );

    if (widget.reduceMotion) return bot;

    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, child) {
        return Transform.scale(
          scale: 1.0 + (_pulse.value * 0.04),
          child: child,
        );
      },
      child: bot,
    );
  }
}
