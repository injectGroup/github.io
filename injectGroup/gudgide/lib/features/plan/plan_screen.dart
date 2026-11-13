import 'package:flutter/material.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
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
        final selectDuration =
            reduceMotion ? Duration.zero : const Duration(milliseconds: 280);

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
                'Choose how you want to use gudgide. Prices follow your '
                '${PaymentsService.label(gateway)} corridor.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              _PlanTierCard(
                selected: !isPlus,
                duration: selectDuration,
                title: 'Free',
                subtitle:
                    'Onboarding, Journey milestones, Discover directory, and General AI facts.',
                trailing: isPlus
                    ? OutlinedButton(
                        onPressed: () => session.setPlanTier(PlanTier.free),
                        child: const Text('Select'),
                      )
                    : const Chip(label: Text('Current')),
                onSelect: () => session.setPlanTier(PlanTier.free),
              ),
              const SizedBox(height: 8),
              _PlanTierCard(
                selected: isPlus,
                duration: selectDuration,
                title: 'gudgide Plus',
                subtitle: session.paymentRegion == 'UK'
                    ? 'Priority Agency desk, advisor booking discounts · £9.99/mo'
                    : 'Priority Agency desk, advisor booking discounts · ₦7,500/mo',
                trailing: isPlus
                    ? const Chip(label: Text('Current'))
                    : OutlinedButton(
                        onPressed: () => _upgradeToPlus(context),
                        child: const Text('Upgrade'),
                      ),
                onSelect: () {
                  if (!isPlus) {
                    _upgradeToPlus(context);
                  }
                },
              ),
              const SizedBox(height: 24),
              Text(
                'Advisor session',
                style: Theme.of(context).textTheme.titleMedium,
              ),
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

/// Selectable Free / Plus tile — gold fill tracks [selected], not the CTA.
class _PlanTierCard extends StatelessWidget {
  const _PlanTierCard({
    required this.selected,
    required this.duration,
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.onSelect,
  });

  final bool selected;
  final Duration duration;
  final String title;
  final String subtitle;
  final Widget trailing;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final brightness = Theme.of(context).brightness;
    // Why: selected = brand gold so Free (when current) wins over Upgrade CTA.
    final gold = brightness == Brightness.dark
        ? GudGideColors.goldBright
        : GudGideColors.primary;
    final bg = selected ? gold : scheme.surfaceContainerHighest;
    final fg = selected
        ? (brightness == Brightness.dark
            ? GudGideColors.secondaryBackground
            : Colors.white)
        : scheme.onSurface;
    final muted = selected ? fg.withValues(alpha: 0.85) : scheme.onSurfaceVariant;
    final borderColor = selected ? gold : scheme.outlineVariant;

    return Semantics(
      button: true,
      selected: selected,
      label: title,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: selected ? null : onSelect,
          borderRadius: BorderRadius.circular(16),
          child: AnimatedContainer(
            duration: duration,
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: borderColor,
                width: selected ? 2 : 1,
              ),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: gold.withValues(alpha: 0.35),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : const [],
            ),
            transform: Matrix4.identity()
              ..scaleByDouble(
                selected ? 1.015 : 1.0,
                selected ? 1.015 : 1.0,
                1,
                1,
              ),
            transformAlignment: Alignment.center,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AnimatedScale(
                  scale: selected ? 1.0 : 0.85,
                  duration: duration,
                  curve: Curves.easeOutBack,
                  child: Icon(
                    selected
                        ? Icons.check_circle_rounded
                        : Icons.circle_outlined,
                    color: selected ? fg : scheme.outline,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              color: fg,
                              fontWeight:
                                  selected ? FontWeight.w700 : FontWeight.w600,
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: muted,
                            ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Theme(
                  // Why: Chip / OutlinedButton on gold need readable contrast.
                  data: Theme.of(context).copyWith(
                    chipTheme: Theme.of(context).chipTheme.copyWith(
                          backgroundColor: selected
                              ? fg.withValues(alpha: 0.18)
                              : null,
                          labelStyle: TextStyle(
                            color: selected ? fg : null,
                            fontWeight: FontWeight.w600,
                          ),
                          side: selected
                              ? BorderSide(color: fg.withValues(alpha: 0.4))
                              : null,
                        ),
                    outlinedButtonTheme: OutlinedButtonThemeData(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: selected ? fg : scheme.primary,
                        side: BorderSide(
                          color: selected ? fg : scheme.outline,
                        ),
                      ),
                    ),
                  ),
                  child: trailing,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
