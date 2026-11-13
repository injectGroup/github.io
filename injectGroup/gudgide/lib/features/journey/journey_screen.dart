import 'package:flutter/material.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/features/plan/plan_screen.dart';
import 'package:gudgide/features/settings/settings_screen.dart';
import 'package:gudgide/core/theme_controller.dart';
import 'package:gudgide/services/payments.dart';
import 'package:gudgide/widgets/bot_avatar.dart';
import 'package:gudgide/widgets/feedback_screen.dart';

class JourneyScreen extends StatelessWidget {
  const JourneyScreen({
    super.key,
    required this.session,
    this.themeController,
  });

  final SessionState session;
  final ThemeController? themeController;

  static const milestones = [
    'Eligibility & route clarity',
    'Documents assembled',
    'Application submitted',
    'Decision received',
    'Travel & first 90 days',
    'Advisor checkpoint (paid)',
  ];

  @override
  Widget build(BuildContext context) {
    final step = session.journeyStep.clamp(0, milestones.length - 1);
    final gateway = PaymentsService.gatewayForRegion(session.paymentRegion);
    final gated = session.identityLevel < 100;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Row(
          children: [
            const BotAvatar(shape: BotShape.circle, size: 40),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Journey · ${session.pathway?.label ?? 'Pathway'}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            IconButton(
              onPressed: () => showMenuFeedback(context, session, 'Journey'),
              icon: const Icon(Icons.rate_review_outlined),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Stage: ${session.readinessStage ?? '—'}',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 8),
        Text(
          'Corridor: ${session.corridor == Corridor.nigeria ? 'Nigeria' : 'United Kingdom'}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (gated) ...[
          const SizedBox(height: 8),
          Text(
            'You can review milestones now. Completing paid advisor steps needs 100% identity.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: themeController == null
              ? null
              : () => SettingsScreen.open(
                    context,
                    session: session,
                    themeController: themeController!,
                  ),
          icon: const Icon(Icons.swap_horiz),
          label: const Text('Change guide / pathway'),
        ),
        const SizedBox(height: 16),
        ...List.generate(milestones.length, (i) {
          final done = i < step;
          final current = i == step;
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                Icon(
                  done
                      ? Icons.check_circle
                      : current
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                  size: 22,
                  color: done || current
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(milestones[i])),
              ],
            ),
          );
        }),
        if (session.badges.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('Badges', style: Theme.of(context).textTheme.labelLarge),
          Wrap(
            spacing: 8,
            children: session.badges
                .map(
                  (b) => Chip(
                    label: Text(b),
                    visualDensity: VisualDensity.compact,
                  ),
                )
                .toList(),
          ),
        ],
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () {
            if (step >= milestones.length - 1) {
              if (gated) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Complete identity verification before booking an advisor.',
                    ),
                  ),
                );
                return;
              }
              PlanScreen.open(context, session);
              return;
            }
            session.advanceJourney();
          },
          child: Text(
            step >= milestones.length - 1
                ? 'Book advisor (${PaymentsService.label(gateway)})'
                : 'Complete milestone',
          ),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => PlanScreen.open(context, session),
          child: const Text('View Plan & Plus billing'),
        ),
      ],
    );
  }
}
