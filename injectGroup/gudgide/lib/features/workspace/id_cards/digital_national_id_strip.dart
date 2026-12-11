import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/app_haptics.dart';
import 'package:gudgide/core/iso_countries.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/workspace/id_cards/digital_id_card_models.dart';
import 'package:gudgide/features/workspace/id_cards/digital_id_card_sample.dart';
import 'package:gudgide/features/workspace/id_cards/digital_id_card_screen.dart';
import 'package:gudgide/features/workspace/id_cards/digital_national_id_models.dart';
import 'package:gudgide/services/workspace_service.dart';
import 'package:gudgide/widgets/option_picker_screen.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// Horizontal national IDs strip: NIN / national ID card / NINO.
class DigitalNationalIdStrip extends StatelessWidget {
  const DigitalNationalIdStrip({
    super.key,
    required this.service,
  });

  final WorkspaceService service;

  Future<void> _add(BuildContext context) async {
    final messenger = TopNoticeMessenger.of(context);
    final kind = await showModalBottomSheet<DigitalNationalIdKind>(
      context: context,
      showDragHandle: false,
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.badge_outlined),
                title: const Text('Nigeria NIN slip'),
                subtitle: const Text('Front and back'),
                onTap: () =>
                    Navigator.pop(ctx, DigitalNationalIdKind.ninSlip),
              ),
              ListTile(
                leading: const Icon(Icons.credit_card_outlined),
                title: const Text('National ID card'),
                subtitle: const Text('Any country — front and back'),
                onTap: () =>
                    Navigator.pop(ctx, DigitalNationalIdKind.nationalIdCard),
              ),
              ListTile(
                leading: const Icon(Icons.mail_outline),
                title: const Text('UK NINO letter'),
                subtitle: const Text('National Insurance number letter or card'),
                onTap: () =>
                    Navigator.pop(ctx, DigitalNationalIdKind.ninoLetter),
              ),
            ],
          ),
        );
      },
    );
    if (kind == null || !context.mounted) return;

    DigitalIdCountry country = kind.defaultCountry;
    if (kind.needsCountryPicker) {
      PickerOption<String> option(IsoCountry c) =>
          PickerOption<String>(value: c.code, label: c.label);
      final chosen = await SearchableOptionPickerScreen.open<String>(
        context,
        title: 'Issuing country',
        searchHint: 'Search country or code…',
        selected: null,
        options: IsoCountries.all.map(option).toList(growable: false),
        suggested: IsoCountries.suggested.map(option).toList(growable: false),
      );
      if (chosen == null || !context.mounted) return;
      final parsed = DigitalIdCountry.tryParse(chosen);
      if (parsed == null) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Could not use that country code.')),
        );
        return;
      }
      country = parsed;
    }

    try {
      final book = await service.createNationalId(
        kind: kind,
        country: country,
      );
      if (!context.mounted) return;
      await DigitalNationalIdScreen.open(
        context,
        service: service,
        nationalIdId: book.id,
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not add national ID: $e')),
      );
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    DigitalNationalIdBook book,
  ) async {
    await AppHaptics.hold();
    if (!context.mounted) return;
    final messenger = TopNoticeMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete national ID?'),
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
      await service.deleteNationalId(book.id);
      await AppHaptics.heavy();
      if (!context.mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('${book.displayTitle} deleted')),
      );
    } catch (e) {
      await AppHaptics.warning();
      messenger.showSnackBar(
        SnackBar(content: Text('Could not delete ID: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<DigitalNationalIdBook>>(
      stream: service.watchNationalIds(),
      builder: (context, snap) {
        final books = snap.data ?? const <DigitalNationalIdBook>[];

        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'National IDs',
                style: GudGideChromeText.sectionTitle(context),
              ),
              const SizedBox(height: 4),
              Text(
                'NIN slip, national ID card, or UK NINO. '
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
                        headline: book.kind.label,
                        sublabel: book.label.isEmpty
                            ? (book.isFullySample
                                ? 'Sample'
                                : '${book.uploadedPageCount}/${book.pages.length}')
                            : book.label,
                        onTap: () async {
                          await AppHaptics.light();
                          if (!context.mounted) return;
                          await DigitalNationalIdScreen.open(
                            context,
                            service: service,
                            nationalIdId: book.id,
                          );
                        },
                        onLongPress: () => _confirmDelete(context, book),
                      ),
                      const SizedBox(width: 10),
                    ],
                    _AddChip(onTap: () => _add(context)),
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
  const _AddChip({required this.onTap});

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
              'ID',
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
