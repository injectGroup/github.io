import 'package:flutter/material.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/feature_flags.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/discover/listing_detail_screen.dart';
import 'package:gudgide/services/directory_service.dart';
import 'package:gudgide/services/feedback_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/feedback_screen.dart';
import 'package:gudgide/widgets/top_notice.dart';

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({
    super.key,
    required this.session,
    this.loadListings,
  });

  final SessionState session;

  /// Why: widget tests inject seed fallbacks without initializing Firestore.
  final Future<List<DirectoryListing>> Function(Corridor corridor)?
      loadListings;

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  DirectoryService? _directory;
  late Future<List<DirectoryListing>> _listings;
  late Corridor _loadedCorridor;

  SessionState get session => widget.session;

  Future<List<DirectoryListing>> _loadFor(Corridor corridor) {
    final inject = widget.loadListings;
    if (inject != null) return inject(corridor);
    return (_directory ??= DirectoryService()).loadForCorridor(corridor);
  }

  @override
  void initState() {
    super.initState();
    _loadedCorridor = session.corridor;
    _listings = _loadFor(_loadedCorridor);
    // Why: Settings mutates the same SessionState instance; didUpdateWidget
    // cannot see corridor flips (old/new widget share one object). Listen.
    session.addListener(_onSession);
  }

  @override
  void didUpdateWidget(covariant DiscoverScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session != widget.session) {
      oldWidget.session.removeListener(_onSession);
      widget.session.addListener(_onSession);
      _reloadIfCorridorChanged();
    }
  }

  @override
  void dispose() {
    session.removeListener(_onSession);
    super.dispose();
  }

  void _onSession() {
    if (!mounted) return;
    _reloadIfCorridorChanged();
  }

  void _reloadIfCorridorChanged() {
    final next = session.corridor;
    if (next == _loadedCorridor) return;
    setState(() {
      _loadedCorridor = next;
      _listings = _loadFor(next);
    });
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final uk = session.corridor == Corridor.uk;
    final scheme = Theme.of(context).colorScheme;
    final gated = session.identityLevel < 100;
    return FutureBuilder<List<DirectoryListing>>(
      future: _listings,
      builder: (context, snap) {
        final items = (snap.data ??
                (uk ? DirectoryService.ukFallback : DirectoryService.ngFallback))
            .where(
              (l) =>
                  FeatureFlags.companyListings ||
                  !DirectoryService.isPartnerListing(l),
            )
            .toList();
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    uk ? 'Discover near you (UK hubs)' : 'Discover (Nigeria)',
                    style: GudGideChromeText.pageTitle(context),
                  ),
                ),
                IconButton(
                  tooltip: 'Feedback',
                  onPressed: () =>
                      showMenuFeedback(context, session, 'Discover'),
                  icon: const AppIcon(GudgideIcon.feedback),
                ),
              ],
            ),
            const SizedBox(height: 12),
            AppSectionIntro(
              title: 'About this directory',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    uk
                        ? 'Showing listings for hubs ${UkHubs.postcodes.join(', ')} filtered to your area.'
                        : 'Nigeria-side directory for pre-departure services.',
                  ),
                  if (snap.connectionState == ConnectionState.waiting)
                    const Padding(
                      padding: EdgeInsets.only(top: 12),
                      child: LinearProgressIndicator(minHeight: 2),
                    ),
                  if (FeatureFlags.companyListings && gated) ...[
                    const SizedBox(height: 8),
                    const Text(
                      'Browse freely. Contact / booking actions unlock at 100% identity.',
                    ),
                  ],
                ],
              ),
            ),
            AppSectionCard(
              title: 'Listings',
              bottomPadding: 8,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final l in items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Material(
                        color: scheme.surfaceContainerHighest
                            .withValues(alpha: 0.35),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: scheme.outlineVariant.withValues(alpha: 0.35),
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => _openListing(context, l, gated: gated),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l.name,
                                  style:
                                      Theme.of(context).textTheme.labelLarge,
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
                ],
              ),
            ),
            // Why: Meet & Greet venues are partner hospitality, hidden in v1.
            if (FeatureFlags.companyListings)
              AppSectionCard(
                title: 'Meet & Greet',
                bottomPadding: 14,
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
                          onPressed: () async {
                            await FeedbackService().submit(
                              session: session,
                              menu: 'Meet & Greet',
                              note: 'Waitlist interest from Discover',
                            );
                            if (!context.mounted) return;
                            TopNoticeMessenger.of(context).showSnackBar(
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
            AppSectionCard(
              title: 'Categories',
              bottomPadding: 14,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  Chip(
                    avatar: const AppBrandIcon(
                      GudgideBrandIcon.discoverFaith,
                      size: 20,
                    ),
                    label: const Text('Religious'),
                  ),
                  Chip(
                    avatar: const AppBrandIcon(
                      GudgideBrandIcon.discoverStores,
                      size: 20,
                    ),
                    label: const Text('Shops'),
                  ),
                  Chip(
                    avatar: const AppBrandIcon(
                      GudgideBrandIcon.discoverServices,
                      size: 20,
                    ),
                    label: const Text('Services'),
                  ),
                  Chip(
                    avatar: const AppBrandIcon(
                      GudgideBrandIcon.discoverSupport,
                      size: 20,
                    ),
                    label: const Text('Support'),
                  ),
                  if (FeatureFlags.companyListings)
                    Chip(
                      avatar: const AppBrandIcon(
                        GudgideBrandIcon.discoverTravel,
                        size: 20,
                      ),
                      label: const Text('Travel'),
                    ),
                ],
              ),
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
    ListingDetailScreen.open(
      context,
      listing: listing,
      gated: gated,
    );
  }
}
