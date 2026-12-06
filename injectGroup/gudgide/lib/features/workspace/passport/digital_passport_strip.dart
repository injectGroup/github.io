import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/app_haptics.dart';
import 'package:gudgide/core/iso_countries.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/workspace/passport/digital_passport_models.dart';
import 'package:gudgide/features/workspace/passport/digital_passport_sample.dart';
import 'package:gudgide/features/workspace/passport/digital_passport_screen.dart';
import 'package:gudgide/services/workspace_service.dart';
import 'package:gudgide/widgets/option_picker_screen.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// Horizontal passport strip: existing books + a single **Add passport**.
///
/// Add opens the searchable country picker (any ISO country), creates a sample
/// book, then opens it for upload. Long-press a book to delete.
class DigitalPassportStrip extends StatelessWidget {
  const DigitalPassportStrip({
    super.key,
    required this.service,
  });

  final WorkspaceService service;

  Future<void> _add(BuildContext context) async {
    final messenger = TopNoticeMessenger.of(context);
    await AppHaptics.selection();
    if (!context.mounted) return;
    PickerOption<String> option(IsoCountry c) =>
        PickerOption<String>(value: c.code, label: c.label);

    final chosen = await SearchableOptionPickerScreen.open<String>(
      context,
      title: 'Add a passport',
      searchHint: 'Search country or code…',
      selected: null,
      options: IsoCountries.all.map(option).toList(growable: false),
      suggested: IsoCountries.suggested.map(option).toList(growable: false),
    );
    if (chosen == null || !context.mounted) return;

    final nationality = DigitalPassportNationality.tryParse(chosen);
    if (nationality == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not use that country code.')),
      );
      return;
    }

    try {
      final book = await service.createPassport(nationality: nationality);
      if (!context.mounted) return;
      await DigitalPassportScreen.open(
        context,
        service: service,
        passportId: book.id,
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not add passport: $e')),
      );
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    DigitalPassportBook book,
  ) async {
    final messenger = TopNoticeMessenger.of(context);
    // Why: long-press hold should feel armed before the delete dialog appears.
    await AppHaptics.hold();
    if (!context.mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete passport?'),
        content: Text(
          'Remove ${book.displayTitle} from your digital books? '
          'Uploaded page images stay in storage until cleaned up separately.',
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
      await service.deletePassport(book.id);
      await AppHaptics.heavy();
      if (!context.mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('${book.displayTitle} deleted')),
      );
    } catch (e) {
      await AppHaptics.warning();
      messenger.showSnackBar(
        SnackBar(content: Text('Could not delete passport: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<DigitalPassportBook>>(
      stream: service.watchPassports(),
      builder: (context, snap) {
        final books = snap.data ?? const <DigitalPassportBook>[];

        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Passports',
                style: GudGideChromeText.sectionTitle(context),
              ),
              const SizedBox(height: 4),
              Text(
                'Add any country’s passport, then upload pages. '
                'Long-press a book to delete it.',
                style: GudGideChromeText.description(context),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 130,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final book in books) ...[
                      DigitalPassportCoverThumb(
                        nationality: book.nationality,
                        label: book.label.isEmpty
                            ? (book.isFullySample
                                ? 'Sample'
                                : '${book.uploadedPageCount}p')
                            : book.label,
                        onTap: () async {
                          await AppHaptics.light();
                          if (!context.mounted) return;
                          await DigitalPassportScreen.open(
                            context,
                            service: service,
                            passportId: book.id,
                          );
                        },
                        onLongPress: () => _confirmDelete(context, book),
                      ),
                      const SizedBox(width: 10),
                    ],
                    _AddPassportChip(onTap: () => _add(context)),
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

class _AddPassportChip extends StatelessWidget {
  const _AddPassportChip({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        width: 88,
        height: 88 * (125 / 88),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: scheme.outlineVariant,
            width: 1.5,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add, color: scheme.primary),
            const SizedBox(height: 6),
            Text(
              'Add',
              style: TextStyle(
                color: scheme.primary,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
            Text(
              'passport',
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
