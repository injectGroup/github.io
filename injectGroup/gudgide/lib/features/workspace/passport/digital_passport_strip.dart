import 'package:flutter/material.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/workspace/passport/digital_passport_models.dart';
import 'package:gudgide/features/workspace/passport/digital_passport_sample.dart';
import 'package:gudgide/features/workspace/passport/digital_passport_screen.dart';
import 'package:gudgide/services/workspace_service.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// UK / Nigeria passport-shaped thumbnails for All and Travel segments.
///
/// Both nationalities always appear side by side. Settings travel passports
/// do not hide a column — Add under each section creates that country's book.
class DigitalPassportStrip extends StatelessWidget {
  const DigitalPassportStrip({
    super.key,
    required this.service,
  });

  final WorkspaceService service;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<DigitalPassportBook>>(
      stream: service.watchPassports(),
      builder: (context, snap) {
        final books = snap.data ?? const <DigitalPassportBook>[];
        final gb = books
            .where((b) => b.nationality == DigitalPassportNationality.gb)
            .toList();
        final ng = books
            .where((b) => b.nationality == DigitalPassportNationality.ng)
            .toList();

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
                'Open a digital UK or Nigeria passport. Sample pages until you '
                'upload — keep it like your physical book.',
                style: GudGideChromeText.description(context),
              ),
              const SizedBox(height: 12),
              // Why: UK and Nigeria should read as one peer band, not stacked
              // or gated by Settings travel-document selection.
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _NationalityColumn(
                      nationality: DigitalPassportNationality.gb,
                      books: gb,
                      service: service,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _NationalityColumn(
                      nationality: DigitalPassportNationality.ng,
                      books: ng,
                      service: service,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _NationalityColumn extends StatelessWidget {
  const _NationalityColumn({
    required this.nationality,
    required this.books,
    required this.service,
  });

  final DigitalPassportNationality nationality;
  final List<DigitalPassportBook> books;
  final WorkspaceService service;

  Future<void> _add(BuildContext context) async {
    final messenger = TopNoticeMessenger.of(context);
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

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          nationality.sectionTitle,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 8),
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
                  onTap: () => DigitalPassportScreen.open(
                    context,
                    service: service,
                    passportId: book.id,
                  ),
                ),
                const SizedBox(width: 10),
              ],
              _AddPassportChip(
                nationality: nationality,
                onTap: () => _add(context),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AddPassportChip extends StatelessWidget {
  const _AddPassportChip({
    required this.nationality,
    required this.onTap,
  });

  final DigitalPassportNationality nationality;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cover = DigitalPassportTheme.coverColor(nationality);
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
            color: cover.withValues(alpha: 0.45),
            width: 1.5,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add, color: cover),
            const SizedBox(height: 6),
            Text(
              'Add',
              style: TextStyle(
                color: cover,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
            Text(
              'passport',
              style: TextStyle(
                color: cover.withValues(alpha: 0.8),
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
