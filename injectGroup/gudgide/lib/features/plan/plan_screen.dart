import 'package:flutter/material.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/user_profile.dart';
import 'package:gudgide/services/payments.dart';
import 'package:gudgide/widgets/feedback_screen.dart';

/// Plus subscription and paid advisor billing (Stripe UK / Paystack NG).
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
    final gateway = PaymentsService.gatewayForRegion(session.paymentRegion);
    final isPlus = session.profile.planTier == PlanTier.plus;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Plan'),
        actions: [
          IconButton(
            onPressed: () => showMenuFeedback(context, session, 'Plan'),
            icon: const Icon(Icons.rate_review_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Text(
            'Choose how you want to use gudgide. Payments use '
            '${PaymentsService.label(gateway)} for your corridor.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              title: const Text('Free'),
              subtitle: const Text(
                'Onboarding, Journey milestones, Discover directory, and General AI facts.',
              ),
              trailing: isPlus
                  ? OutlinedButton(
                      onPressed: () => session.setPlanTier(PlanTier.free),
                      child: const Text('Select'),
                    )
                  : const Chip(label: Text('Current')),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              title: const Text('gudgide Plus'),
              subtitle: Text(
                session.paymentRegion == 'UK'
                    ? 'Priority Agency desk, advisor booking discounts · £9.99/mo via Stripe'
                    : 'Priority Agency desk, advisor booking discounts · ₦7,500/mo via Paystack',
              ),
              isThreeLine: true,
              trailing: isPlus
                  ? const Chip(label: Text('Current'))
                  : FilledButton(
                      onPressed: () async {
                        final intent = PaymentsService.createCheckoutIntent(
                          region: session.paymentRegion,
                          product: 'gudgide_plus_monthly',
                          amountMinor:
                              session.paymentRegion == 'UK' ? 999 : 750000,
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
                              'Plus activated (checkout ${intent['status']} via '
                              '${PaymentsService.label(gateway)}). Receipt emailed; team notified.',
                            ),
                          ),
                        );
                      },
                      child: const Text('Upgrade'),
                    ),
            ),
          ),
          const SizedBox(height: 24),
          Text('Advisor session', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(
            'Book a paid human advisor checkpoint for personalised route questions '
            '(HITL). This is separate from Plus.',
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
                    'Advisor intent ready · ${intent['currency']} ${intent['amountMinor']} via '
                    '${PaymentsService.label(gateway)}. Team notified at team@gudgide.com.',
                  ),
                ),
              );
            },
            child: Text('Book advisor (${PaymentsService.label(gateway)})'),
          ),
          const SizedBox(height: 24),
          Text('Billing corridor', style: Theme.of(context).textTheme.titleMedium),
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
  }
}
