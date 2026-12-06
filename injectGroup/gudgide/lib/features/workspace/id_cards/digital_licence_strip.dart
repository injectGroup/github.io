import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/app_haptics.dart';
import 'package:gudgide/core/iso_countries.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/workspace/id_cards/digital_id_card_models.dart';
import 'package:gudgide/features/workspace/id_cards/digital_id_card_sample.dart';
import 'package:gudgide/features/workspace/id_cards/digital_id_card_screen.dart';
import 'package:gudgide/features/workspace/id_cards/digital_licence_models.dart';
import 'package:gudgide/services/workspace_service.dart';
import 'package:gudgide/widgets/option_picker_screen.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// Horizontal licences strip: existing cards + a single **Add licence**.
class DigitalLicenceStrip extends StatelessWidget {
  const DigitalLicenceStrip({
    super.key,
    required this.service,
  });

  final WorkspaceService service;

  Future<void> _add(BuildContext context) async {
    final messenger = TopNoticeMessenger.of(context);
    PickerOption<String> option(IsoCountry c) =>
        PickerOption<String>(value: c.code, label: c.label);

    final chosen = await SearchableOptionPickerScreen.open<String>(
      context,
      title: 'Add a driving licence',
      searchHint: 'Search country or code…',
      selected: null,
      options: IsoCountries.all.map(option).toList(growable: false),
      suggested: IsoCountries.suggested.map(option).toList(growable: false),
    );
    if (chosen == null || !context.mounted) return;

    final country = DigitalIdCountry.tryParse(chosen);
    if (country == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not use that country code.')),
      );
      return;
    }

    try {
      final book = await service.createLicence(country: country);
      if (!context.mounted) return;
      await DigitalLicenceScreen.open(
        context,
        service: service,
        licenceId: book.id,
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not add licence: $e')),
      );
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    DigitalLicenceBook book,
  ) async {
    await AppHaptics.hold();
    if (!context.mounted) return;
    final messenger = TopNoticeMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete licence?'),
        content: Text(
          'Remove ${book.displayTitle} from your digital cards?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await service.deleteLicence(book.id);
      await AppHaptics.heavy();
      if (!context.mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('${book.displayTitle} deleted')),
      );
    } catch (e) {
      await AppHaptics.warning();
      messenger.showSnackBar(
        SnackBar(content: Text('Could not delete licence: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<DigitalLicenceBook>>(
      stream: service.watchLicences(),
      builder: (context, snap) {
        final books = snap.data ?? const <DigitalLicenceBook>[];

        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Licences',
                style: GudGideChromeText.sectionTitle(context),
              ),
              const SizedBox(height: 4),
              Text(
                'Add any country’s driving licence, then upload front and back. '
                'Long-press a card to delete it.',
                style: GudGideChromeText.description(context),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 92,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final book in books) ...[
                      DigitalIdCardThumb(
                        country: book.country,
                        headline: 'Driving licence',
                        sublabel: book.label.isEmpty
                            ? (book.isFullySample
                                ? 'Sample'
                                : '${book.uploadedPageCount}/2')
                            : book.label,
                        onTap: () async {
                          await AppHaptics.light();
                          if (!context.mounted) return;
                          await DigitalLicenceScreen.open(
                            context,
                            service: service,
                            licenceId: book.id,
                          );
                        },
                        onLongPress: () => _confirmDelete(context, book),
                      ),
                      const SizedBox(width: 10),
                    ],
                    _AddChip(
                      label: 'licence',
                      onTap: () => _add(context),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AddChip extends StatelessWidget {
  const _AddChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 120,
        height: 120 / 1.586,
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: scheme.outlineVariant,
            width: 1.5,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add, color: scheme.primary),
            const SizedBox(height: 4),
            Text(
              'Add',
              style: TextStyle(
                color: scheme.primary,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
            Text(
              label,
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
