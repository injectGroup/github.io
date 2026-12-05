import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/adaptive/adaptive.dart';
import 'package:gudgide/core/app_nav_scope.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/directory_geo.dart';
import 'package:gudgide/core/discover_taxonomy.dart';
import 'package:gudgide/core/feature_flags.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/iso_countries.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/discover/listing_detail_screen.dart';
import 'package:gudgide/features/discover/oisc_search_sheet.dart';
import 'package:gudgide/services/directory_service.dart';
import 'package:gudgide/services/feedback_service.dart';
import 'package:gudgide/services/location_gate.dart';
import 'package:gudgide/widgets/adaptive_two_pane.dart';
import 'package:gudgide/widgets/address_finder_screen.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/feedback_screen.dart';
import 'package:gudgide/widgets/top_notice.dart';
import 'package:url_launcher/url_launcher.dart';

enum _DiscoverSegment { nearMe, essentials }

/// Discover directory category destinations (bottom submenu).
class _DiscoverCategory {
  const _DiscoverCategory({
    required this.id,
    required this.label,
    required this.icon,
  });

  final String id;
  final String label;
  final GudgideIcon icon;
}

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({
    super.key,
    required this.session,
    this.loadListings,
    this.locationGate,
  });

  final SessionState session;

  /// Why: widget tests inject seed fallbacks without initializing Firestore.
  final Future<List<DirectoryListing>> Function(Corridor corridor)?
      loadListings;

  final LocationGateClient? locationGate;

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  DirectoryService? _directory;
  late Future<List<DirectoryListing>> _listings;
  late Corridor _loadedCorridor;
  String? _loadedDestination;
  late String _selectedCategoryId;
  bool _userPickedCategory = false;
  _DiscoverSegment _segment = _DiscoverSegment.nearMe;
  DiscoverRadius _radius = DiscoverRadius.mi5;
  double? _overrideLat;
  double? _overrideLng;
  String? _overrideLabel;
  DirectoryListing? _selectedListing;

  SessionState get session => widget.session;

  List<_DiscoverCategory> get _categories {
    final cats = [
      for (final id in DiscoverNearMeCategory.all)
        _DiscoverCategory(
          id: id,
          label: DiscoverNearMeCategory.label(id),
          icon: DiscoverNearMeCategory.icon(id),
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

  double? get _anchorLat =>
      _overrideLat ?? session.profile.addressLat;
  double? get _anchorLng =>
      _overrideLng ?? session.profile.addressLng;

  String get _locationLabel {
    if (_overrideLabel != null && _overrideLabel!.isNotEmpty) {
      return _overrideLabel!;
    }
    final p = session.profile;
    final postal = p.addressPostalCode.trim();
    final city = p.addressCity.trim();
    if (postal.isNotEmpty && city.isNotEmpty) return '$city · $postal';
    if (postal.isNotEmpty) return postal;
    if (city.isNotEmpty) return city;
    if (_anchorLat != null) return 'Current location';
    return 'Set your address';
  }

  bool get _hasAnchor => _anchorLat != null && _anchorLng != null;

  Future<List<DirectoryListing>> _loadFor(Corridor corridor) {
    final inject = widget.loadListings;
    if (inject != null) return inject(corridor);
    // Why: settlement essentials follow destination (UK↔NG); inject still
    // corridor-keyed for tests.
    return (_directory ??= DirectoryService()).loadForMember(
      corridor: corridor,
      destinationCountry: session.destinationCountry,
    );
  }

  Future<void> _refreshListings() async {
    final future = _loadFor(_loadedCorridor);
    setState(() => _listings = future);
    await future;
  }

  @override
  void initState() {
    super.initState();
    _loadedCorridor = session.corridor;
    _loadedDestination = session.destinationCountry;
    _listings = _loadFor(_loadedCorridor);
    _selectedCategoryId = _categories.first.id;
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
    setState(() {});
  }

  void _reloadIfCorridorChanged() {
    final next = session.corridor;
    final nextDest = session.destinationCountry;
    if (next == _loadedCorridor && nextDest == _loadedDestination) return;
    setState(() {
      _loadedCorridor = next;
      _loadedDestination = nextDest;
      _listings = _loadFor(next);
      _userPickedCategory = false;
      _overrideLat = null;
      _overrideLng = null;
      _overrideLabel = null;
    });
  }

  String _resolveCategoryId(List<DirectoryListing> visibleNearMe) {
    final categories = _categories;
    if (_userPickedCategory &&
        categories.any((c) => c.id == _selectedCategoryId)) {
      return _selectedCategoryId;
    }
    for (final c in categories) {
      if (visibleNearMe.any(
        (l) => l.categoryNormalized == DiscoverNearMeCategory.normalize(c.id),
      )) {
        return c.id;
      }
    }
    return categories.first.id;
  }

  Future<void> _openAddressFinder() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => AddressFinderScreen(session: session),
      ),
    );
    if (!mounted) return;
    setState(() {
      _overrideLat = null;
      _overrideLng = null;
      _overrideLabel = null;
    });
  }

  Future<void> _useGps() async {
    final gate = widget.locationGate ?? GeolocatorLocationGate();
    final result = await gate.requestLocationDetailed();
    final fix = result.fix;
    if (fix == null) {
      if (!mounted) return;
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not read your location — try again or set an address'),
        ),
      );
      return;
    }
    setState(() {
      _overrideLat = fix.latitude;
      _overrideLng = fix.longitude;
      _overrideLabel = 'Current location';
    });
  }

  Future<void> _runListingAction(
    BuildContext context,
    DirectoryListing listing,
  ) async {
    final action = listing.action;
    if (action == DiscoverListingAction.oiscSearch) {
      await OiscSearchSheet.open(context, session: session);
      return;
    }
    if (action == DiscoverListingAction.journey) {
      final target = listing.journeyTarget ?? 'journey.stages';
      await openAppNavTarget(context, target);
      return;
    }
    if (action == DiscoverListingAction.tel && listing.phone.isNotEmpty) {
      final uri = Uri(scheme: 'tel', path: listing.phone);
      await launchUrl(uri);
      return;
    }
    if ((action == DiscoverListingAction.url ||
            action == DiscoverListingAction.maps) &&
        listing.sourceUrl.isNotEmpty) {
      final uri = Uri.tryParse(listing.sourceUrl);
      if (uri != null) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
      return;
    }
    await ListingDetailScreen.open(
      context,
      listing: listing,
      gated: session.identityLevel < 100,
      session: session,
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final scheme = Theme.of(context).colorScheme;
    final gated = session.identityLevel < 100;
    final categories = _categories;
    // Why: empty FutureBuilder fallback follows destination (settlement), not
    // guide-market corridor alone.
    final fallbackNg = isNgDestination(session.destinationCountry);
    return FutureBuilder<List<DirectoryListing>>(
      future: _listings,
      builder: (context, snap) {
        final all = (snap.data ??
                (fallbackNg
                    ? DirectoryService.ngFallback
                    : DirectoryService.ukFallback))
            .where(
              (l) =>
                  FeatureFlags.companyListings ||
                  !DirectoryService.isPartnerListing(l),
            )
            .toList();

        final essentials = DirectoryService.filterEssentials(all);
        // Why: auto-pick needs every Near Me row (any category), not the current filter.
        final allNearMe = all
            .where((l) => l.isNearMe && !DirectoryService.isPartnerListing(l))
            .toList();

        // Prefer a category that has rows when auto-picking.
        final selectedId = _resolveCategoryId(allNearMe);
        if (selectedId != _selectedCategoryId) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted || _userPickedCategory) return;
            if (_selectedCategoryId == selectedId) return;
            setState(() => _selectedCategoryId = selectedId);
          });
        }
        // Why: without an anchor, radius filtering is meaningless — show UK-wide
        // (or NG-wide) curated rows so reviewers never see an empty shell.
        final effectiveRadius =
            _hasAnchor ? _radius : DiscoverRadius.ukWide;
        final nearItems = DirectoryService.filterNearMe(
          all: all,
          categoryId: selectedId,
          anchorLat: _anchorLat,
          anchorLng: _anchorLng,
          radius: effectiveRadius,
        );

        final thinNearMe = _hasAnchor &&
            nearItems.length < 2 &&
            _segment == _DiscoverSegment.nearMe &&
            _radius != DiscoverRadius.ukWide;

        final useTwoPane = AdaptiveWindow.of(context).useTwoPane;

        void openListing(DirectoryListing l, {required bool essentials}) {
          if (useTwoPane) {
            setState(() => _selectedListing = l);
            return;
          }
          if (essentials) {
            _runListingAction(context, l);
            return;
          }
          ListingDetailScreen.open(
            context,
            listing: l,
            gated: gated,
            session: session,
          );
        }

        final listPane = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: RefreshIndicator(
                onRefresh: _refreshListings,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(0, 12, 0, 24),
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              fallbackNg
                                  ? 'Discover (Nigeria)'
                                  : 'Discover',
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
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: SegmentedButton<_DiscoverSegment>(
                        segments: const [
                          ButtonSegment(
                            value: _DiscoverSegment.nearMe,
                            label: Text('Near Me'),
                            icon: Icon(Icons.near_me_outlined, size: 18),
                          ),
                          ButtonSegment(
                            value: _DiscoverSegment.essentials,
                            label: Text('Essentials'),
                            icon: Icon(Icons.shield_outlined, size: 18),
                          ),
                        ],
                        selected: {_segment},
                        onSelectionChanged: (next) {
                          if (next.isEmpty) return;
                          setState(() => _segment = next.first);
                        },
                    ),
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: AppSectionIntro(
                      title: _segment == _DiscoverSegment.nearMe
                          ? 'About Near Me'
                          : 'About Settlement Essentials',
                      child: Text(
                        _segment == _DiscoverSegment.nearMe
                            ? (fallbackNg
                                ? 'Amenities and services near you while settling in Nigeria. Widen the radius if few results show.'
                                : 'Diaspora amenities near your profile address (or GPS). Widen the radius if few results show.')
                            : (fallbackNg
                                ? 'High-stakes Nigeria settlement resources — immigration, identity, banking, and housing safety — shown regardless of distance.'
                                : 'High-stakes national resources — immigration, NHS, safety, and consular — shown regardless of distance.'),
                      ),
                    ),
                  ),
                  if (_segment == _DiscoverSegment.nearMe) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: AppSectionCard(
                        title: 'Your location',
                        bottomPadding: 12,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Showing results near $_locationLabel',
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                FilledButton.tonal(
                                  onPressed: _openAddressFinder,
                                  child: Text(
                                    _hasAnchor ||
                                            session.profile.addressPostalCode
                                                .isNotEmpty
                                        ? 'Change address'
                                        : 'Add address',
                                  ),
                                ),
                                OutlinedButton(
                                  onPressed: _useGps,
                                  child: const Text('Use GPS'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Search radius',
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final r in DiscoverRadius.values)
                                  ChoiceChip(
                                    label: Text(r.label),
                                    selected: _radius == r,
                                    onSelected: (_) =>
                                        setState(() => _radius = r),
                                  ),
                              ],
                            ),
                            if (thinNearMe) ...[
                              const SizedBox(height: 10),
                              Text(
                                'Few listings in this radius. Widen the search or open Settlement Essentials.',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(color: scheme.onSurfaceVariant),
                              ),
                              const SizedBox(height: 8),
                              FilledButton(
                                onPressed: () => setState(() {
                                  if (_radius == DiscoverRadius.ukWide) {
                                    _segment = _DiscoverSegment.essentials;
                                  } else {
                                    _radius = _radius.nextWider;
                                  }
                                }),
                                child: Text(
                                  _radius == DiscoverRadius.ukWide
                                      ? 'Open Essentials'
                                      : 'Widen to ${_radius.nextWider.label}',
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: Text(
                        'Listings',
                        style: GudGideChromeText.sectionTitle(context),
                      ),
                    ),
                    if (snap.connectionState == ConnectionState.waiting)
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16),
                        child: LinearProgressIndicator(minHeight: 2),
                      ),
                    if (nearItems.isEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                        child: Text(
                          'No listings in this category yet for this radius.',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                        ),
                      )
                    else
                      for (final l in nearItems)
                        _ListingRow(
                          listing: l,
                          selected: useTwoPane &&
                              _selectedListing?.id == l.id,
                          distanceMiles: DirectoryService.distanceMiles(
                            listing: l,
                            anchorLat: _anchorLat,
                            anchorLng: _anchorLng,
                          ),
                          onTap: () => openListing(l, essentials: false),
                        ),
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
                            ],
                          ),
                        ),
                      ),
                  ] else ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: Text(
                        'Settlement Essentials',
                        style: GudGideChromeText.sectionTitle(context),
                      ),
                    ),
                    if (essentials.isEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                        child: Text(
                          'Essentials will appear here after the directory seed is loaded.',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                        ),
                      )
                    else
                      for (final l in essentials)
                        _ListingRow(
                          listing: l,
                          selected: useTwoPane &&
                              _selectedListing?.id == l.id,
                          showEssentialsBadge: true,
                          onTap: () => openListing(l, essentials: true),
                        ),
                  ],
                ],
                ),
              ),
            ),
            if (_segment == _DiscoverSegment.nearMe)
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

        if (!useTwoPane) return listPane;

        final selected = _selectedListing;
        final detailPane = selected == null
            ? Center(
                child: Text(
                  'Select a listing',
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
              )
            : ListingDetailScreen(
                listing: selected,
                gated: gated,
                session: session,
                embedded: true,
              );

        return AdaptiveTwoPane(
          startPane: listPane,
          endPane: detailPane,
          paneProportion: 0.42,
        );
      },
    );
  }
}

class _ListingRow extends StatelessWidget {
  const _ListingRow({
    required this.listing,
    required this.onTap,
    this.distanceMiles,
    this.showEssentialsBadge = false,
    this.selected = false,
  });

  final DirectoryListing listing;
  final VoidCallback onTap;
  final double? distanceMiles;
  final bool showEssentialsBadge;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final checked = listing.verifiedAt;
    final pending = listing.isPendingReview;
    final meta = <String>[
      DiscoverNearMeCategory.label(listing.categoryNormalized),
      if (listing.area.isNotEmpty) listing.area,
      if (distanceMiles != null) formatMiles(distanceMiles!),
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected
            ? scheme.primaryContainer.withValues(alpha: 0.55)
            : scheme.surfaceContainerHighest.withValues(alpha: 0.35),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.zero,
          side: BorderSide(
            color: selected
                ? scheme.primary.withValues(alpha: 0.45)
                : scheme.outlineVariant.withValues(alpha: 0.35),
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
                Row(
                  children: [
                    Expanded(
                      child: Text(listing.name, style: textTheme.titleMedium),
                    ),
                    if (showEssentialsBadge)
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: Icon(
                          Icons.shield_outlined,
                          size: 18,
                          color: scheme.primary,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(meta, style: GudGideChromeText.description(context)),
                const SizedBox(height: 4),
                Text(listing.blurb, style: textTheme.bodySmall),
                if (checked != null || pending) ...[
                  const SizedBox(height: 6),
                  Text(
                    pending
                        ? 'Recently updated — review pending'
                        : 'Checked ${_formatChecked(checked!)}'
                            '${listing.sourceLabel.isNotEmpty ? ' · ${listing.sourceLabel}' : ''}',
                    style: textTheme.labelSmall?.copyWith(
                      color: pending
                          ? scheme.tertiary
                          : scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _formatChecked(DateTime at) {
    final local = at.toLocal();
    return '${local.day}/${local.month}/${local.year}';
  }
}

/// Category submenu — Admin section bar language (horizontally scrollable).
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
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: categories.length,
            itemBuilder: (context, index) {
              final cat = categories[index];
              final selected = cat.id == selectedId;
              return InkWell(
                onTap: () => onSelect(cat.id),
                child: SizedBox(
                  width: 76,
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
                            color: selected
                                ? scheme.primary.withValues(alpha: 0.18)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: AppIcon(
                            cat.icon,
                            size: 22,
                            color: selected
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
                            color: selected
                                ? scheme.primary
                                : scheme.onSurfaceVariant,
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w500,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
