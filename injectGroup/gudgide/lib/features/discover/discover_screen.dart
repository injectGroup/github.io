import 'package:flutter/material.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/widgets/feedback_sheet.dart';

class DiscoverScreen extends StatelessWidget {
  const DiscoverScreen({super.key, required this.session});

  final SessionState session;

  static const _ukSeed = [
    _Listing('RCCG parish', 'Religious', 'London WC1'),
    _Listing('MFM fellowship', 'Religious', 'Birmingham B1'),
    _Listing('African grocery', 'Shops', 'Manchester M1'),
    _Listing('Community mosque', 'Religious', 'Edinburgh EH1'),
    _Listing('Barber & salon', 'Services', 'Cardiff CF10'),
    _Listing('Legal clinic (info)', 'Support', 'London EC1'),
  ];

  static const _ngSeed = [
    _Listing('UK visa info hub', 'Support', 'Lagos'),
    _Listing('Travel agency partner desk', 'Travel', 'Abuja'),
    _Listing('Document prep centre', 'Services', 'Port Harcourt'),
  ];

  @override
  Widget build(BuildContext context) {
    final uk = session.corridor == Corridor.uk;
    final items = uk ? _ukSeed : _ngSeed;
    final scheme = Theme.of(context).colorScheme;
    final panelDecoration = BoxDecoration(
      color: scheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: scheme.outline.withValues(alpha: 0.2)),
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                uk ? 'Discover near you (UK hubs)' : 'Discover (Nigeria)',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            IconButton(
              tooltip: 'Feedback',
              onPressed: () => showMenuFeedback(context, session, 'Discover'),
              icon: const Icon(Icons.rate_review_outlined),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          uk
              ? 'Showing listings for hubs ${UkHubs.postcodes.join(', ')} filtered to your area.'
              : 'Nigeria-side directory for pre-departure services.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 16),
        ...items.map(
          (l) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: panelDecoration,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.name, style: Theme.of(context).textTheme.labelLarge),
                  const SizedBox(height: 4),
                  Text(
                    '${l.category} · ${l.area}',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text('Meet & Greet', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: panelDecoration,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Coming soon — gudgide hosted meet-ups for Nigerians.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 8),
              Text(
                'Would you use this? Leave feedback.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => showMenuFeedback(
                  context,
                  session,
                  'Meet & Greet',
                ),
                child: const Text('Interest feedback'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Listing {
  const _Listing(this.name, this.category, this.area);
  final String name;
  final String category;
  final String area;
}
