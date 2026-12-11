import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/app_nav_scope.dart';
import 'package:gudgide/core/discover_taxonomy.dart';
import 'package:gudgide/core/feature_flags.dart';
import 'package:gudgide/core/profile_gate_notices.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/features/discover/oisc_search_sheet.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/services/directory_service.dart';
import 'package:gudgide/services/feedback_service.dart';
import 'package:gudgide/core/inline_notice_manager.dart';
import 'package:gudgide/widgets/inline_notice.dart';
import 'package:gudgide/widgets/top_notice.dart';
import 'package:url_launcher/url_launcher.dart';

/// Full-screen Discover listing detail with native actions.
class ListingDetailScreen extends StatefulWidget {
  const ListingDetailScreen({
    super.key,
    required this.listing,
    required this.gated,
    required this.session,
    this.embedded = false,
  });

  final DirectoryListing listing;
  final bool gated;
  final SessionState session;

  /// When true (TwoPane end pane), hide the route back button.
  final bool embedded;

  static Future<void> open(
    BuildContext context, {
    required DirectoryListing listing,
    required bool gated,
    required SessionState session,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ListingDetailScreen(
          listing: listing,
          gated: gated,
          session: session,
        ),
      ),
    );
  }

  @override
  State<ListingDetailScreen> createState() => _ListingDetailScreenState();
}

class _ListingDetailScreenState extends State<ListingDetailScreen> {
  DirectoryListing get listing => widget.listing;
  SessionState get session => widget.session;

  bool get _saved =>
      session.profile.savedListingIds.contains(listing.id);

  Future<void> _toggleSave() async {
    final ids = List<String>.from(session.profile.savedListingIds);
    final adding = !ids.contains(listing.id);
    if (adding) {
      ids.add(listing.id);
    } else {
      ids.remove(listing.id);
    }
    session.patchProfile((cur) => cur.copyWith(savedListingIds: ids));
    try {
      await AuthService().persistSavedListingIds(session);
    } catch (_) {
      // Local save still useful offline; next lean save will retry.
    }
    if (!mounted) return;
    setState(() {});
    TopNoticeMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(adding ? 'Saved to your list' : 'Removed from saved'),
      ),
    );
  }

  Future<void> _call() async {
    if (listing.phone.isEmpty) return;
    await launchUrl(Uri(scheme: 'tel', path: listing.phone));
  }

  Future<void> _directions() async {
    if (listing.hasCoords) {
      final uri = Uri.parse(
        'https://maps.apple.com/?daddr=${listing.lat},${listing.lng}',
      );
      await launchUrl(uri, mode: LaunchMode.externalApplication);
      return;
    }
    final q = Uri.encodeComponent(
      [listing.address, listing.area, listing.name]
          .where((s) => s.trim().isNotEmpty)
          .join(', '),
    );
    if (q.isEmpty) return;
    await launchUrl(
      Uri.parse('https://maps.apple.com/?q=$q'),
      mode: LaunchMode.externalApplication,
    );
  }

  Future<void> _openSource() async {
    final uri = Uri.tryParse(listing.sourceUrl);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _report() async {
    final note =
        'Report incorrect information for listing ${listing.id} (${listing.name}): ';
    final controller = TextEditingController(text: note);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Report incorrect information'),
        content: TextField(
          controller: controller,
          maxLines: 4,
          decoration: const InputDecoration(
            hintText: 'What is wrong with this listing?',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Send'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final result = await FeedbackService().submit(
      session: session,
      menu: 'Discover',
      kind: 'listing_report',
      note: controller.text.trim(),
    );
    if (!mounted) return;
    TopNoticeMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.ok
              ? 'Thanks — we will review this listing'
              : (result.message ?? 'Could not send report'),
        ),
      ),
    );
  }

  void _showVerifiedSheet() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: false,
      builder: (ctx) {
        final checked = listing.verifiedAt;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  listing.isPendingReview
                      ? 'Review pending'
                      : 'Source check',
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  listing.isPendingReview
                      ? 'This listing’s source changed and is waiting for a fresh check. Details may be briefly out of date.'
                      : 'gudgide periodically re-checks allowlisted source pages for Settlement Essentials and curated listings.',
                ),
                if (checked != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Last checked: ${checked.toLocal()}',
                    style: Theme.of(ctx).textTheme.bodySmall,
                  ),
                ],
                if (listing.sourceLabel.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Source: ${listing.sourceLabel}',
                    style: Theme.of(ctx).textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _primaryAction() async {
    final action = listing.action;
    if (action == DiscoverListingAction.oiscSearch) {
      await OiscSearchSheet.open(context, session: session);
      return;
    }
    if (action == DiscoverListingAction.journey) {
      await openAppNavTarget(
        context,
        listing.journeyTarget ?? 'journey.stages',
      );
      return;
    }
    if (action == DiscoverListingAction.tel) {
      await _call();
      return;
    }
    if (action == DiscoverListingAction.url ||
        action == DiscoverListingAction.maps) {
      await _openSource();
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final checked = listing.verifiedAt;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !widget.embedded,
        title: Text(listing.name),
        actions: [
          IconButton(
            tooltip: _saved ? 'Remove saved' : 'Save',
            onPressed: _toggleSave,
            icon: Icon(_saved ? Icons.bookmark : Icons.bookmark_border),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${DiscoverNearMeCategory.label(listing.categoryNormalized)} · ${listing.area}',
                style: text.titleSmall,
              ),
              if (listing.address.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(listing.address, style: text.bodyMedium),
              ],
              if (listing.hours.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text('Hours: ${listing.hours}', style: text.bodyMedium),
              ],
              const SizedBox(height: 8),
              InkWell(
                onTap: _showVerifiedSheet,
                child: Text(
                  listing.isPendingReview
                      ? 'Recently updated — review pending'
                      : checked != null
                          ? 'Checked ${checked.day}/${checked.month}/${checked.year}'
                              '${listing.sourceLabel.isNotEmpty ? ' · ${listing.sourceLabel}' : ''}'
                          : listing.sourceLabel.isNotEmpty
                              ? 'Source: ${listing.sourceLabel}'
                              : 'Tap for source check details',
                  style: text.labelMedium?.copyWith(
                    color: listing.isPendingReview
                        ? scheme.tertiary
                        : scheme.primary,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: SingleChildScrollView(
                  child: Text(listing.blurb, style: text.bodyLarge),
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (listing.phone.isNotEmpty ||
                      listing.action == DiscoverListingAction.tel)
                    FilledButton.tonal(
                      onPressed: _call,
                      child: const Text('Call'),
                    ),
                  if (listing.hasCoords ||
                      listing.address.isNotEmpty ||
                      listing.area.isNotEmpty)
                    FilledButton.tonal(
                      onPressed: _directions,
                      child: const Text('Directions'),
                    ),
                  if (listing.sourceUrl.isNotEmpty)
                    OutlinedButton(
                      onPressed: _openSource,
                      child: const Text('Official source'),
                    ),
                  if (listing.action != null &&
                      listing.action != DiscoverListingAction.tel &&
                      listing.action != DiscoverListingAction.url &&
                      listing.action != DiscoverListingAction.maps)
                    FilledButton(
                      onPressed: _primaryAction,
                      child: Text(
                        listing.action == DiscoverListingAction.oiscSearch
                            ? 'Find advisers'
                            : listing.action == DiscoverListingAction.journey
                                ? 'Open Journey'
                                : 'Continue',
                      ),
                    ),
                  TextButton(
                    onPressed: _report,
                    child: const Text('Report incorrect information'),
                  ),
                ],
              ),
              if (FeatureFlags.companyListings) ...[
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () {
                    final messenger = TopNoticeMessenger.of(context);
                    Navigator.of(context).pop();
                    if (widget.gated) {
                      ProfileGateNotices.show(
                        context,
                        session: session,
                        reason: ProfileGateReason.discoverContact,
                      );
                      return;
                    }
                    messenger.showSnackBar(
                      inlineNoticeSnackBar(
                        context,
                        message:
                            'Request noted for ${listing.name}. Agency desk will follow up.',
                        kind: InlineNoticeKind.success,
                      ),
                    );
                  },
                  child: Text(
                    widget.gated ? 'Verify to contact' : 'Request intro',
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
