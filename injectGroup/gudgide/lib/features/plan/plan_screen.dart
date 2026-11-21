import 'package:flutter/material.dart';
import 'package:gudgide/core/feature_flags.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/user_profile.dart';
import 'package:gudgide/services/ai_usage_service.dart';
import 'package:gudgide/services/payments.dart';
import 'package:gudgide/widgets/feedback_screen.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// Plan comparison (UK GBP / Nigeria NGN). Plus checkout is not live yet, and
/// the plan tier is written by Functions only — this screen never sets it.
class PlanScreen extends StatefulWidget {
  const PlanScreen({super.key, required this.session});

  final SessionState session;

  static Future<void> open(BuildContext context, SessionState session) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlanScreen(session: session),
      ),
    );
  }

  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  // Why: created once — recreating the stream on every session notify would
  // resubscribe and flicker the credits line.
  late final Stream<Map<String, dynamic>?> _usage =
      AiUsageService().watchUsage();

  SessionState get session => widget.session;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final gateway = PaymentsService.gatewayForRegion(session.paymentRegion);
        final isPlus = session.profile.planTier == PlanTier.plus;
        final reduceMotion = MediaQuery.disableAnimationsOf(context);
        final animDuration =
            reduceMotion ? Duration.zero : const Duration(milliseconds: 220);

        return Scaffold(
          appBar: AppBar(
            title: const Text('Plan'),
            actions: [
              IconButton(
                onPressed: () => showMenuFeedback(context, session, 'Plan'),
                icon: const AppIcon(GudgideIcon.feedback),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              Text(
                'Choose how you want to use gudgide. Prices follow your '
                '${PaymentsService.label(gateway)} corridor.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              Card(
                child: ListTile(
                  title: const Text('Free'),
                  subtitle: Text(
                    'Onboarding, Journey Stage 1, Discover directory, Community '
                    'Lounge peer chat, general AI facts, and '
                    '${AiAllowance.starterCredits} one-time starter AI credits '
                    '(then human-only Lounge until Plus).',
                  ),
                  isThreeLine: true,
                  // Why: gold Filled style marks the active tier — Free when current,
                  // not the Plus Upgrade CTA.
                  trailing: _PlanActionSwap(
                    duration: animDuration,
                    child: isPlus
                        ? const SizedBox.shrink(key: ValueKey('free-hidden'))
                        : _goldCurrentButton(
                            key: const ValueKey('free-current'),
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Card(
                child: ListTile(
                  title: const Text('gudgide Plus'),
                  subtitle: Text(
                    'Journey Stages 2–7, Journey chat rooms, Community Lounge, '
                    '${AiAllowance.plusMonthlyMessages} AI guide messages a '
                    'month, document checks, Smart Notes and reminders · '
                    '${session.paymentRegion == 'UK' ? '£7.99/mo' : '₦5,000/mo'}',
                  ),
                  isThreeLine: true,
                  trailing: _PlanActionSwap(
                    duration: animDuration,
                    child: isPlus
                        ? _goldCurrentButton(
                            key: const ValueKey('plus-current'),
                          )
                        : const OutlinedButton(
                            key: ValueKey('plus-soon'),
                            onPressed: null,
                            child: Text('Coming soon'),
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              StreamBuilder<Map<String, dynamic>?>(
                stream: _usage,
                builder: (context, snap) {
                  final left = AiAllowance.creditsLeft(
                    session.profile.planTier,
                    snap.data,
                    now: DateTime.now(),
                  );
                  return Text(
                    isPlus
                        ? 'AI messages left this month: $left'
                        : 'Starter AI credits left: $left',
                    style: Theme.of(context).textTheme.titleSmall,
                  );
                },
              ),
              if (FeatureFlags.advisors) ...[
                const SizedBox(height: 24),
                Text(
                  'Advisor session',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  'Book a paid human advisor checkpoint for personalised route questions. '
                  'This is separate from Plus.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 12),
                FilledButton.tonal(
                  onPressed: () async {
                    final intent = PaymentsService.createCheckoutIntent(
                      region: session.paymentRegion,
                      product: 'advisor_session',
                      amountMinor:
                          session.paymentRegion == 'UK' ? 9900 : 7500000,
                    );
                    await PaymentsService().reportCheckoutEvent(
                      intent: intent,
                      email: session.profile.email,
                      status: 'recorded',
                    );
                    if (!context.mounted) return;
                    TopNoticeMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Advisor intent ready · ${intent['currency']} ${intent['amountMinor']}. '
                          'Team notified at team@gudgide.com.',
                        ),
                      ),
                    );
                  },
                  child: const Text('Book advisor'),
                ),
              ],
              const SizedBox(height: 24),
              Text(
                'Billing corridor',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  session.corridor.name == 'uk' ? 'United Kingdom' : 'Nigeria',
                ),
                subtitle: Text(PaymentsService.label(gateway)),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Gold primary fill like Upgrade — stays on the active tier only.
  static Widget _goldCurrentButton({required Key key}) {
    return Builder(
      builder: (context) {
        final scheme = Theme.of(context).colorScheme;
        return FilledButton(
          key: key,
          style: FilledButton.styleFrom(
            disabledBackgroundColor: scheme.primary,
            disabledForegroundColor: scheme.onPrimary,
          ),
          onPressed: null,
          child: const Text('Current'),
        );
      },
    );
  }
}

/// Cross-fades Free / Plus trailing actions so selection changes read clearly.
class _PlanActionSwap extends StatelessWidget {
  const _PlanActionSwap({required this.duration, required this.child});

  final Duration duration;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: duration,
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) {
        return FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.92, end: 1).animate(animation),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}
