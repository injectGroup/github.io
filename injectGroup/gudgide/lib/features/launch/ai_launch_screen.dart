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
    required this.onLogIn,
  });

  final VoidCallback onContinue;

  /// Returning members skip the welcome and go straight to sign-in.
  final VoidCallback onLogIn;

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
    // Why: the Log in button needs ~60px more. On short screens tighten the
    // spacing and shrink the avatar so the sign-in button still fits.
    final compact = MediaQuery.sizeOf(context).height < 700;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // Why: hands-meet lives on BrandColdStartScreen; AI launch keeps the
            // compact static row (same as onboarding) so the beat is not doubled.
            Padding(
              padding: EdgeInsets.fromLTRB(16, compact ? 8 : 12, 16, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: GudGideBrandMark(
                  logoSize: 40,
                ),
              ),
            ),
            Expanded(
              child: FadeTransition(
                opacity: fade,
                child: SlideTransition(
                  position: slide,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(24, compact ? 12 : 20, 24, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: _GeneralAiHero(
                            reduceMotion: reduceMotion,
                            size: compact ? 64 : 96,
                          ),
                        ),
                        SizedBox(height: compact ? 8 : 16),
                        // Why: left-aligned copy inside a centered column keeps
                        // side margins even without a ragged centered rag.
                        Align(
                          alignment: Alignment.center,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 420),
                            child: Text(
                              GudGideLegal.aiLaunchBody,
                              textAlign: TextAlign.left,
                              style: textTheme.bodyMedium?.copyWith(
                                color: scheme.onSurfaceVariant,
                                height: 1.45,
                              ),
                            ),
                          ),
                        ),
                        SizedBox(height: compact ? 8 : 14),
                        // Why: one dense diaspora pile (static) replaces the
                        // tiny animated cubes — premium first-open presence.
                        const Expanded(
                          child: _DiasporaBotPileImage(),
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
              padding: EdgeInsets.fromLTRB(24, compact ? 4 : 8, 24, compact ? 4 : 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton(
                    onPressed: widget.onContinue,
                    child: const Text('Continue with AI guide'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: widget.onLogIn,
                    child: const Text('Log in'),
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

class _DiasporaBotPileImage extends StatelessWidget {
  const _DiasporaBotPileImage();

  static const assetPath = 'assets/launch/diaspora_bot_pile.jpg';

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label:
          'Diverse AI companion characters wearing traditional diaspora hats, '
          'including a red Nigeria bot in a Hausa fila',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Image.asset(
          assetPath,
          fit: BoxFit.cover,
          alignment: Alignment.center,
          width: double.infinity,
          height: double.infinity,
          filterQuality: FilterQuality.medium,
        ),
      ),
    );
  }
}

class _GeneralAiHero extends StatefulWidget {
  const _GeneralAiHero({required this.reduceMotion, this.size = 96});

  final bool reduceMotion;
  final double size;

  @override
  State<_GeneralAiHero> createState() => _GeneralAiHeroState();
}

class _GeneralAiHeroState extends State<_GeneralAiHero> {
  final _rng = math.Random();
  Timer? _smileTimer;
  BotMood _mood = BotMood.neutral;

  @override
  void initState() {
    super.initState();
    if (!widget.reduceMotion) _scheduleSmile();
  }

  @override
  void didUpdateWidget(covariant _GeneralAiHero oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.reduceMotion) {
      _smileTimer?.cancel();
      _smileTimer = null;
      if (_mood != BotMood.neutral) {
        setState(() => _mood = BotMood.neutral);
      }
    } else if (_smileTimer == null) {
      _scheduleSmile();
    }
  }

  /// Why: launch-only smile — bob/sway + blink live in [BotAvatar]; other
  /// screens keep mood-driven mouths without a smile timer.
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Why: glossy cube + idle motion come from BotAvatar; no extra scale pulse.
    return BotAvatar(
      shape: BotShape.square,
      size: widget.size,
      animate: !widget.reduceMotion,
      mood: _mood,
    );
  }
}
