import 'package:flutter/material.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/user_profile.dart';
import 'package:gudgide/services/payments.dart';
import 'package:gudgide/widgets/feedback_screen.dart';

/// Plus subscription and paid advisor billing (UK GBP / Nigeria NGN).
class PlanScreen extends StatelessWidget {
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
                  subtitle: const Text(
                    'Onboarding, Journey milestones, Discover directory, and General AI facts.',
                  ),
                  // Why: gold Filled style marks the active tier — Free when current,
                  // not the Plus Upgrade CTA.
                  trailing: _PlanActionSwap(
                    duration: animDuration,
                    child: isPlus
                        ? OutlinedButton(
                            key: const ValueKey('free-select'),
                            onPressed: () =>
                                session.setPlanTier(PlanTier.free),
                            child: const Text('Select'),
                          )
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
                    session.paymentRegion == 'UK'
                        ? 'Priority Agency desk, advisor booking discounts · £9.99/mo'
                        : 'Priority Agency desk, advisor booking discounts · ₦7,500/mo',
                  ),
                  isThreeLine: true,
                  trailing: _PlanActionSwap(
                    duration: animDuration,
                    child: isPlus
                        ? _goldCurrentButton(
                            key: const ValueKey('plus-current'),
                          )
                        : OutlinedButton(
                            key: const ValueKey('plus-upgrade'),
                            onPressed: () => _upgradeToPlus(context),
                            child: const Text('Upgrade'),
                          ),
                  ),
                ),
              ),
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
                  ScaffoldMessenger.of(context).showSnackBar(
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

  Future<void> _upgradeToPlus(BuildContext context) async {
    final intent = PaymentsService.createCheckoutIntent(
      region: session.paymentRegion,
      product: 'gudgide_plus_monthly',
      amountMinor: session.paymentRegion == 'UK' ? 999 : 750000,
    );
    session.setPlanTier(PlanTier.plus);
    await PaymentsService().reportCheckoutEvent(
      intent: intent,
      email: session.profile.email,
      status: 'recorded',
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Plus activated (checkout ${intent['status']}). '
          'Receipt emailed; team notified.',
        ),
      ),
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
