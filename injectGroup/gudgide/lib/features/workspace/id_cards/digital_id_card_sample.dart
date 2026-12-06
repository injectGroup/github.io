import 'package:material_ui/material_ui.dart';
import 'package:gudgide/features/workspace/id_cards/digital_id_card_models.dart';
import 'package:gudgide/features/workspace/id_cards/digital_national_id_models.dart';

/// Framework sample art for digital ID card faces (not a forgeable copy).
abstract final class DigitalIdCardTheme {
  static Color coverColor(DigitalIdCountry c) {
    if (c == DigitalIdCountry.gb) return const Color(0xFF7A1F3D);
    if (c == DigitalIdCountry.ng) return const Color(0xFF0B5C2E);
    return const Color(0xFF1B3A5C);
  }

  static Color coverAccent(DigitalIdCountry c) {
    if (c == DigitalIdCountry.gb) return const Color(0xFFE8B4C4);
    if (c == DigitalIdCountry.ng) return const Color(0xFFE8D48B);
    return const Color(0xFFD7E2F0);
  }

  static String countryLine(DigitalIdCountry c) {
    if (c == DigitalIdCountry.gb) return 'UNITED\nKINGDOM';
    if (c == DigitalIdCountry.ng) return 'FEDERAL\nREPUBLIC\nOF NIGERIA';
    final name = c.countryName.toUpperCase();
    if (name.length <= 14) return name;
    final words = name.split(' ');
    if (words.length == 1) return name;
    final mid = (words.length / 2).ceil();
    return '${words.take(mid).join(' ')}\n${words.skip(mid).join(' ')}';
  }
}

/// Card-shaped thumbnail (≈ credit-card 85.6:53.98 → ~1.586:1).
class DigitalIdCardThumb extends StatelessWidget {
  const DigitalIdCardThumb({
    super.key,
    required this.country,
    required this.headline,
    this.sublabel = '',
    this.width = 120,
    this.onTap,
    this.onLongPress,
  });

  final DigitalIdCountry country;
  final String headline;
  final String sublabel;
  final double width;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final height = width / 1.586;
    final cover = DigitalIdCardTheme.coverColor(country);
    final accent = DigitalIdCardTheme.coverAccent(country);
    return Semantics(
      button: onTap != null || onLongPress != null,
      label: '$headline${sublabel.trim().isEmpty ? '' : ', $sublabel'}',
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: cover,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: accent.withValues(alpha: 0.55),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.2),
                blurRadius: 6,
                offset: const Offset(1, 2),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: width - 20,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      DigitalIdCardTheme.countryLine(country),
                      style: TextStyle(
                        color: accent,
                        fontWeight: FontWeight.w700,
                        fontSize: 9,
                        height: 1.15,
                        letterSpacing: 0.4,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      headline.toUpperCase(),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.95),
                        fontWeight: FontWeight.w800,
                        fontSize: 11,
                        letterSpacing: 0.6,
                      ),
                    ),
                    if (sublabel.trim().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        sublabel,
                        style: TextStyle(
                          color: accent.withValues(alpha: 0.9),
                          fontSize: 9,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Sample or uploaded face for a digital ID page.
class DigitalIdCardPageFace extends StatelessWidget {
  const DigitalIdCardPageFace({
    super.key,
    required this.country,
    required this.page,
    this.headline = 'IDENTITY CARD',
    this.nationalKind,
  });

  final DigitalIdCountry country;
  final DigitalIdPage page;
  final String headline;
  final DigitalNationalIdKind? nationalKind;

  @override
  Widget build(BuildContext context) {
    if (page.hasNetworkImage) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.network(
          page.downloadUrl!,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => _SampleFace(
            country: country,
            page: page,
            headline: headline,
            nationalKind: nationalKind,
          ),
        ),
      );
    }
    return _SampleFace(
      country: country,
      page: page,
      headline: headline,
      nationalKind: nationalKind,
    );
  }
}

class _SampleFace extends StatelessWidget {
  const _SampleFace({
    required this.country,
    required this.page,
    required this.headline,
    this.nationalKind,
  });

  final DigitalIdCountry country;
  final DigitalIdPage page;
  final String headline;
  final DigitalNationalIdKind? nationalKind;

  @override
  Widget build(BuildContext context) {
    final cover = DigitalIdCardTheme.coverColor(country);
    final accent = DigitalIdCardTheme.coverAccent(country);
    final isBack = page.kind == DigitalIdPageKind.back;
    final isLetter = page.kind == DigitalIdPageKind.letter;
    final title = nationalKind?.label.toUpperCase() ?? headline.toUpperCase();

    return DecoratedBox(
      decoration: BoxDecoration(
        color: isLetter
            ? const Color(0xFFF7F4EE)
            : isBack
                ? cover.withValues(alpha: 0.85)
                : cover,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: accent.withValues(alpha: 0.4)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: isLetter
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'HM Revenue & Customs',
                    style: TextStyle(
                      color: cover,
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'National Insurance number',
                    style: TextStyle(
                      color: Colors.black.withValues(alpha: 0.7),
                      fontSize: 10,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'AB 12 34 56 C',
                    style: TextStyle(
                      color: Colors.black.withValues(alpha: 0.85),
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'Sample framework — upload your letter',
                    style: TextStyle(
                      color: Colors.black.withValues(alpha: 0.45),
                      fontSize: 9,
                    ),
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    DigitalIdCardTheme.countryLine(country),
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.w700,
                      fontSize: 10,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isBack ? 'REVERSE' : title,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.95),
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      Container(
                        width: 36,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Icon(
                          Icons.person_outline,
                          color: accent.withValues(alpha: 0.8),
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          isBack
                              ? 'Sample back — upload this face'
                              : 'Sample front — upload this face',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.7),
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
      ),
    );
  }
}
