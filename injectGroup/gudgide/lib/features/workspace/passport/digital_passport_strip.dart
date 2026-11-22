import 'package:flutter/material.dart';
import 'package:gudgide/core/app_nav_scope.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/workspace/passport/digital_passport_models.dart';
import 'package:gudgide/features/workspace/passport/digital_passport_sample.dart';
import 'package:gudgide/features/workspace/passport/digital_passport_screen.dart';
import 'package:gudgide/services/workspace_service.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// UK / Nigeria passport-shaped thumbnails for All and Travel segments.
///
/// Columns follow [SessionState.travelPassports] from Settings (GB / NG only).
class DigitalPassportStrip extends StatelessWidget {
  const DigitalPassportStrip({
    super.key,
    required this.service,
    required this.session,
  });

  final WorkspaceService service;
  final SessionState session;

  static List<DigitalPassportNationality> nationalitiesForTravelPassports(
    Iterable<String> travelPassports,
  ) {
    final out = <DigitalPassportNationality>[];
    final seen = <DigitalPassportNationality>{};
    for (final raw in travelPassports) {
      final nat = DigitalPassportNationality.tryParse(raw);
      if (nat == null || seen.contains(nat)) continue;
      seen.add(nat);
      out.add(nat);
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final nationalities =
            nationalitiesForTravelPassports(session.travelPassports);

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
                    nationalities.isEmpty
                        ? 'Add your travel passports in Settings to show UK '
                            'and/or Nigeria digital books here.'
                        : 'Digital books for the travel passports you selected '
                            'in Settings. Sample pages until you upload.',
                    style: GudGideChromeText.description(context),
                  ),
                  const SizedBox(height: 12),
                  if (nationalities.isEmpty)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => AppNavController.active?.open(
                          context,
                          'settings.profile_fields',
                        ),
                        icon: const Icon(Icons.settings_outlined, size: 18),
                        label: const Text('Open Settings'),
                      ),
                    )
                  else
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var i = 0; i < nationalities.length; i++) ...[
                          if (i > 0) const SizedBox(width: 12),
                          Expanded(
                            child: _NationalityColumn(
                              nationality: nationalities[i],
                              books: books
                                  .where(
                                    (b) => b.nationality == nationalities[i],
                                  )
                                  .toList(),
                              service: service,
                            ),
                          ),
                        ],
                      ],
                    ),
                ],
              ),
            );
          },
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
