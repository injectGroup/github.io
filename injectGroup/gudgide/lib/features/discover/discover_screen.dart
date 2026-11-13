import 'package:flutter/material.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/services/directory_service.dart';
import 'package:gudgide/widgets/feedback_sheet.dart';

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({super.key, required this.session});

  final SessionState session;

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  final _directory = DirectoryService();
  late Future<List<DirectoryListing>> _listings;

  @override
  void initState() {
    super.initState();
    _listings = _directory.loadForCorridor(widget.session.corridor);
  }

  @override
  void didUpdateWidget(covariant DiscoverScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session.corridor != widget.session.corridor) {
      _listings = _directory.loadForCorridor(widget.session.corridor);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final uk = session.corridor == Corridor.uk;
    final scheme = Theme.of(context).colorScheme;
    final panelDecoration = BoxDecoration(
      color: scheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: scheme.outline.withValues(alpha: 0.2)),
    );
    final gated = session.identityLevel < 100;
    return FutureBuilder<List<DirectoryListing>>(
      future: _listings,
      builder: (context, snap) {
        final items = snap.data ??
            (uk ? DirectoryService.ukFallback : DirectoryService.ngFallback);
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
                  onPressed: () =>
                      showMenuFeedback(context, session, 'Discover'),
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
            if (snap.connectionState == ConnectionState.waiting)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: LinearProgressIndicator(minHeight: 2),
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
                    side: BorderSide(
                      color: scheme.outline.withValues(alpha: 0.2),
                    ),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => _openListing(context, l, gated: gated),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l.name,
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${l.category} · ${l.area}',
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(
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
                              content: Text(
                                'You are on the Meet & Greet waitlist',
                              ),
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
            Text(
              'Categories',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            const Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                Chip(label: Text('Religious')),
                Chip(label: Text('Shops')),
                Chip(label: Text('Services')),
                Chip(label: Text('Support')),
                Chip(label: Text('Travel')),
              ],
            ),
          ],
        );
      },
    );
  }

  void _openListing(
    BuildContext context,
    DirectoryListing listing, {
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
