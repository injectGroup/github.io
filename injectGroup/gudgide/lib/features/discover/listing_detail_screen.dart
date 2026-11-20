import 'package:flutter/material.dart';
import 'package:gudgide/core/feature_flags.dart';
import 'package:gudgide/services/directory_service.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// Full-screen Discover listing detail (replaces modal bottom sheet).
class ListingDetailScreen extends StatelessWidget {
  const ListingDetailScreen({
    super.key,
    required this.listing,
    required this.gated,
  });

  final DirectoryListing listing;
  final bool gated;

  static Future<void> open(
    BuildContext context, {
    required DirectoryListing listing,
    required bool gated,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ListingDetailScreen(listing: listing, gated: gated),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(listing.name)),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${listing.category} · ${listing.area}',
                style: text.titleSmall,
              ),
              const SizedBox(height: 16),
              Expanded(
                child: SingleChildScrollView(
                  child: Text(listing.blurb, style: text.bodyLarge),
                ),
              ),
              // Why: contact/booking requests route to the Agency desk, which is
              // hidden in v1 (FeatureFlags.companyListings) until after the Apple gate.
              if (FeatureFlags.companyListings) ...[
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () {
                    // Why: capture messenger before pop — this route's context is disposed after.
                    final messenger = TopNoticeMessenger.of(context);
                    final message = gated
                        ? 'Complete identity verification to request contact / booking.'
                        : 'Request noted for ${listing.name}. Agency desk will follow up.';
                    Navigator.of(context).pop();
                    messenger.showSnackBar(SnackBar(content: Text(message)));
                  },
                  child: Text(gated ? 'Verify to contact' : 'Request intro'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
