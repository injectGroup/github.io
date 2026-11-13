import 'package:flutter/material.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/widgets/feedback_sheet.dart';

class DiscoverScreen extends StatelessWidget {
  const DiscoverScreen({super.key, required this.session});

  final SessionState session;

  static const _ukSeed = [
    _Listing(
      'RCCG parish',
      'Religious',
      'London WC1',
      'Sunday services and community welcome for Nigerian diaspora.',
    ),
    _Listing(
      'MFM fellowship',
      'Religious',
      'Birmingham B1',
      'Prayer meetings and settlement support circles.',
    ),
    _Listing(
      'African grocery',
      'Shops',
      'Manchester M1',
      'Staples, spices, and home comforts from West Africa.',
    ),
    _Listing(
      'Community mosque',
      'Religious',
      'Edinburgh EH1',
      'Open prayer times and local integration programmes.',
    ),
    _Listing(
      'Barber & salon',
      'Services',
      'Cardiff CF10',
      'Afro hair specialists serving the diaspora community.',
    ),
    _Listing(
      'Legal clinic (info)',
      'Support',
      'London EC1',
      'General information sessions — not personalised legal advice.',
    ),
  ];

  static const _ngSeed = [
    _Listing(
      'UK visa info hub',
      'Support',
      'Lagos',
      'Pre-departure briefings with GOV.UK fact sheets.',
    ),
    _Listing(
      'Travel agency partner desk',
      'Travel',
      'Abuja',
      'Flight and document pack coordination (Agency booking later).',
    ),
    _Listing(
      'Document prep centre',
      'Services',
      'Port Harcourt',
      'Passport photos, certifications, and checklist support.',
    ),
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
    final gated = session.identityLevel < 100;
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
        if (gated) ...[
          const SizedBox(height: 8),
          Text(
            'Browse freely. Contact / booking actions unlock at 100% identity.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
          ),
        ],
        const SizedBox(height: 16),
        ...items.map(
          (l) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Material(
              color: scheme.surfaceContainerHighest,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
                side: BorderSide(color: scheme.outline.withValues(alpha: 0.2)),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => _openListing(context, l, gated: gated),
                child: Padding(
                  padding: const EdgeInsets.all(12),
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
                      const SizedBox(height: 4),
                      Text(
                        l.blurb,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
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
                'Coming soon — gudgide hosted meet-ups for Nigerians in the UK.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 8),
              Text(
                'Join the interest waitlist. We will notify you when venues go live.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.tonal(
                    onPressed: () {
                      session.submitFeedback(
                        'Meet & Greet',
                        'Waitlist interest from Discover',
                      );
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('You are on the Meet & Greet waitlist'),
                        ),
                      );
                    },
                    child: const Text('Join waitlist'),
                  ),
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
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text('Categories', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: const [
            Chip(label: Text('Religious')),
            Chip(label: Text('Shops')),
            Chip(label: Text('Services')),
            Chip(label: Text('Support')),
            Chip(label: Text('Travel')),
          ],
        ),
      ],
    );
  }

  void _openListing(
    BuildContext context,
    _Listing listing, {
    required bool gated,
  }) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(listing.name, style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 4),
              Text('${listing.category} · ${listing.area}'),
              const SizedBox(height: 12),
              Text(listing.blurb),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: gated
                    ? () {
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Complete identity verification to request contact / booking.',
                            ),
                          ),
                        );
                      }
                    : () {
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Request noted for ${listing.name}. Agency desk will follow up.',
                            ),
                          ),
                        );
                      },
                child: Text(gated ? 'Verify to contact' : 'Request intro'),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Listing {
  const _Listing(this.name, this.category, this.area, this.blurb);
  final String name;
  final String category;
  final String area;
  final String blurb;
}
