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

/// Discover directory category destinations (bottom submenu).
class _DiscoverCategory {
  const _DiscoverCategory({
    required this.id,
    required this.label,
    required this.icon,
  });

  final String id;
  final String label;

  /// Why: submenus use tintable text icons; 3D clay is main menubar only.
  final GudgideIcon icon;
}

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
  late String _selectedCategoryId;
  bool _userPickedCategory = false;

  SessionState get session => widget.session;

  List<_DiscoverCategory> get _categories {
    final cats = <_DiscoverCategory>[
      const _DiscoverCategory(
        id: 'Religious',
        label: 'Religious',
        icon: GudgideIcon.groups,
      ),
      const _DiscoverCategory(
        id: 'Shops',
        label: 'Shops',
        icon: GudgideIcon.tag,
      ),
      const _DiscoverCategory(
        id: 'Services',
        label: 'Services',
        icon: GudgideIcon.handshake,
      ),
      const _DiscoverCategory(
        id: 'Support',
        label: 'Support',
        icon: GudgideIcon.supportAgent,
      ),
    ];
    if (FeatureFlags.companyListings) {
      cats.add(
        const _DiscoverCategory(
          id: 'Travel',
          label: 'Travel',
          icon: GudgideIcon.flightTakeoff,
        ),
      );
    }
    return cats;
  }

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
    _selectedCategoryId = _categories.first.id;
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
    // Why: Travel may appear/disappear with FeatureFlags; keep selection valid.
    if (!_categories.any((c) => c.id == _selectedCategoryId)) {
      _selectedCategoryId = _categories.first.id;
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
      // Why: corridor flip changes which categories have rows; re-pick unless
      // the member already chose a category this session.
      _userPickedCategory = false;
    });
  }

  /// Prefer a category that actually has rows so Nigeria/UK cold open is not empty.
  String _resolveCategoryId(List<DirectoryListing> visible) {
    final categories = _categories;
    if (_userPickedCategory &&
        categories.any((c) => c.id == _selectedCategoryId)) {
      return _selectedCategoryId;
    }
    for (final c in categories) {
      if (visible.any((l) => l.category == c.id)) return c.id;
    }
    return categories.first.id;
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final uk = session.corridor == Corridor.uk;
    final scheme = Theme.of(context).colorScheme;
    final gated = session.identityLevel < 100;
    final categories = _categories;
    return FutureBuilder<List<DirectoryListing>>(
      future: _listings,
      builder: (context, snap) {
        final visible = (snap.data ??
                (uk ? DirectoryService.ukFallback : DirectoryService.ngFallback))
            .where(
              (l) =>
                  FeatureFlags.companyListings ||
                  !DirectoryService.isPartnerListing(l),
            )
            .toList();
        final selectedId = _resolveCategoryId(visible);
        if (selectedId != _selectedCategoryId) {
          // Why: schedule after build so FutureBuilder can paint once with the
          // auto-picked category without setState during build.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted || _userPickedCategory) return;
            if (_selectedCategoryId == selectedId) return;
            setState(() => _selectedCategoryId = selectedId);
          });
        }
        final items =
            visible.where((l) => l.category == selectedId).toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                // Why: listing rows are full-bleed; header/intro keep 16px inset.
                padding: const EdgeInsets.fromLTRB(0, 12, 0, 24),
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            uk
                                ? 'Discover near you (UK hubs)'
                                : 'Discover (Nigeria)',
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
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: AppSectionIntro(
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
                  ),
                  // Why: Listings heading on scaffold; rows edge-to-edge (shell exception).
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Text(
                      'Listings',
                      style: GudGideChromeText.sectionTitle(context),
                    ),
                  ),
                  if (items.isEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                      child: Text(
                        'No listings in this category yet.',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                      ),
                    )
                  else
                    for (final l in items)
                      _ListingRow(
                        listing: l,
                        onTap: () =>
                            _openListing(context, l, gated: gated),
                      ),
                  // Why: Meet & Greet venues are partner hospitality, hidden in v1.
                  if (FeatureFlags.companyListings)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: AppSectionCard(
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
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(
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
                                      note:
                                          'Waitlist interest from Discover',
                                    );
                                    if (!context.mounted) return;
                                    TopNoticeMessenger.of(context)
                                        .showSnackBar(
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
                    ),
                ],
              ),
            ),
            _DiscoverCategoryBottomBar(
              categories: categories,
              selectedId: selectedId,
              onSelect: (id) => setState(() {
                _userPickedCategory = true;
                _selectedCategoryId = id;
              }),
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

/// Full-bleed listing row — same chrome language as Journey stage rows.
class _ListingRow extends StatelessWidget {
  const _ListingRow({
    required this.listing,
    required this.onTap,
  });

  final DirectoryListing listing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.zero,
          side: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.35),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  listing.name,
                  style: textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  '${listing.category} · ${listing.area}',
                  style: GudGideChromeText.description(context),
                ),
                const SizedBox(height: 4),
                Text(
                  listing.blurb,
                  style: textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Category submenu — Admin section bar language (icon + label, no outer card).
class _DiscoverCategoryBottomBar extends StatelessWidget {
  const _DiscoverCategoryBottomBar({
    required this.categories,
    required this.selectedId,
    required this.onSelect,
  });

  final List<_DiscoverCategory> categories;
  final String selectedId;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context);
    return Material(
      color: scheme.surfaceContainerLowest,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: scheme.outlineVariant.withValues(alpha: 0.45),
            ),
          ),
        ),
        child: SizedBox(
          height: 64,
          child: Row(
            children: [
              for (final cat in categories)
                Expanded(
                  child: InkWell(
                    onTap: () => onSelect(cat.id),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: cat.id == selectedId
                                  ? scheme.primary.withValues(alpha: 0.18)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: AppIcon(
                              cat.icon,
                              size: 22,
                              color: cat.id == selectedId
                                  ? scheme.primary
                                  : scheme.onSurfaceVariant,
                              forceSvg: true,
                              semanticLabel: cat.label,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            cat.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: cat.id == selectedId
                                  ? scheme.primary
                                  : scheme.onSurfaceVariant,
                              fontWeight: cat.id == selectedId
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
