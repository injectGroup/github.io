import 'package:material_ui/material_ui.dart';
import 'package:gudgide/features/workspace/passport/digital_passport_models.dart';

/// Framework sample art for digital passport pages (not a forgeable copy).
abstract final class DigitalPassportTheme {
  static Color coverColor(DigitalPassportNationality n) {
    if (n == DigitalPassportNationality.gb) return const Color(0xFF5C1A2E);
    if (n == DigitalPassportNationality.ng) return const Color(0xFF0B5C2E);
    // Why: generic navy for any other issuing country sample.
    return const Color(0xFF1B3A5C);
  }

  static Color coverAccent(DigitalPassportNationality n) {
    if (n == DigitalPassportNationality.gb) return const Color(0xFFC9A227);
    if (n == DigitalPassportNationality.ng) return const Color(0xFFE8D48B);
    return const Color(0xFFD7E2F0);
  }

  static String countryLine(DigitalPassportNationality n) {
    if (n == DigitalPassportNationality.gb) {
      return 'UNITED KINGDOM OF\nGREAT BRITAIN AND\nNORTHERN IRELAND';
    }
    if (n == DigitalPassportNationality.ng) {
      return 'FEDERAL REPUBLIC\nOF NIGERIA';
    }
    final name = n.countryName.toUpperCase();
    if (name.length <= 18) return name;
    final words = name.split(' ');
    if (words.length == 1) return name;
    final mid = (words.length / 2).ceil();
    return '${words.take(mid).join(' ')}\n${words.skip(mid).join(' ')}';
  }
}

/// Passport-shaped cover thumbnail (ICAO-ish booklet proportion ≈ 88:125).
class DigitalPassportCoverThumb extends StatelessWidget {
  const DigitalPassportCoverThumb({
    super.key,
    required this.nationality,
    this.label = '',
    this.width = 88,
    this.onTap,
    this.onLongPress,
    this.selected = false,
  });

  final DigitalPassportNationality nationality;
  final String label;
  final double width;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final height = width * (125 / 88);
    final cover = DigitalPassportTheme.coverColor(nationality);
    final accent = DigitalPassportTheme.coverAccent(nationality);
    return Semantics(
      button: onTap != null || onLongPress != null,
      label: '${nationality.shortLabel}${label.trim().isEmpty ? '' : ', $label'}',
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(6),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: cover,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: selected ? accent : accent.withValues(alpha: 0.45),
              width: selected ? 2.5 : 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.22),
                blurRadius: 8,
                offset: const Offset(2, 3),
              ),
            ],
          ),
          child: Stack(
            children: [
              // Why: left edge suggests booklet spine thickness.
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: 7,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.18),
                    borderRadius: const BorderRadius.horizontal(
                      left: Radius.circular(6),
                    ),
                  ),
                ),
              ),
              // Why: UK’s 3-line country title overflowed the 88×125 thumb by
              // ~3.4px; scaleDown + no Spacer keeps all nationalities fitting.
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 10, 6, 8),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.center,
                    child: SizedBox(
                      width: width - 16,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.public, size: 16, color: accent),
                          const SizedBox(height: 6),
                          Text(
                            DigitalPassportTheme.countryLine(nationality),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: accent,
                              fontSize: 7,
                              fontWeight: FontWeight.w700,
                              height: 1.1,
                              letterSpacing: 0.3,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'PASSPORT',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: accent,
                              fontSize: 8.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.4,
                            ),
                          ),
                          if (label.trim().isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              label.trim(),
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: accent.withValues(alpha: 0.85),
                                fontSize: 7,
                              ),
                            ),
                          ],
                        ],
                      ),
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

/// Full-size sample page for document or flip-book mode.
class DigitalPassportSamplePage extends StatelessWidget {
  const DigitalPassportSamplePage({
    super.key,
    required this.nationality,
    required this.page,
  });

  final DigitalPassportNationality nationality;
  final DigitalPassportPage page;

  @override
  Widget build(BuildContext context) {
    return switch (page.kind) {
      DigitalPassportPageKind.cover => _CoverPage(nationality: nationality),
      DigitalPassportPageKind.backCover =>
        _BackCoverPage(nationality: nationality),
      DigitalPassportPageKind.bio => _BioPage(nationality: nationality),
      DigitalPassportPageKind.observations =>
        _InteriorPage(nationality: nationality, title: 'Observations'),
      DigitalPassportPageKind.visa ||
      DigitalPassportPageKind.other =>
        _VisaPage(nationality: nationality, title: page.title),
    };
  }
}

class _CoverPage extends StatelessWidget {
  const _CoverPage({required this.nationality});

  final DigitalPassportNationality nationality;

  @override
  Widget build(BuildContext context) {
    final cover = DigitalPassportTheme.coverColor(nationality);
    final accent = DigitalPassportTheme.coverAccent(nationality);
    // Why: Pages-grid tiles are short; scaleDown keeps cover art readable
    // without BOTTOM OVERFLOW banners (~46px on Nigeria).
    return DecoratedBox(
      decoration: BoxDecoration(
        color: cover,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.public, size: 40, color: accent),
                const SizedBox(height: 12),
                Text(
                  DigitalPassportTheme.countryLine(nationality),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: accent,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    height: 1.25,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'PASSPORT',
                  style: TextStyle(
                    color: accent,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 3,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Sample framework — upload your pages',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: accent.withValues(alpha: 0.75),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Physical reverse of the booklet — same cover colour, quieter face.
class _BackCoverPage extends StatelessWidget {
  const _BackCoverPage({required this.nationality});

  final DigitalPassportNationality nationality;

  @override
  Widget build(BuildContext context) {
    final cover = DigitalPassportTheme.coverColor(nationality);
    final accent = DigitalPassportTheme.coverAccent(nationality);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: cover,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Stack(
        children: [
          // Why: spine on the right reads as the closed back of the booklet.
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            width: 10,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.18),
                borderRadius: const BorderRadius.horizontal(
                  right: Radius.circular(4),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(
                width: 200,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'BACK COVER',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: accent.withValues(alpha: 0.9),
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      DigitalPassportTheme.countryLine(nationality),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: accent.withValues(alpha: 0.7),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Upload the back of your passport\nto replace this sample.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: accent.withValues(alpha: 0.65),
                        fontSize: 10,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BioPage extends StatelessWidget {
  const _BioPage({required this.nationality});

  final DigitalPassportNationality nationality;

  static const _fieldLines = [
    'Type / Code / Passport No.',
    'Surname',
    'Given names',
    'Nationality',
    'Date of birth · Sex',
    'Place of birth',
    'Date of issue · Authority',
    'Date of expiry',
  ];

  @override
  Widget build(BuildContext context) {
    final accent = DigitalPassportTheme.coverColor(nationality);
    // Why: grid tiles clip bio sample (~45px overflow); scaleDown + no Spacer.
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFFF4F0E6),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: 220,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  nationality.sectionTitle.toUpperCase(),
                  style: TextStyle(
                    color: accent,
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'BIO DATA PAGE · SAMPLE',
                  style: TextStyle(
                    color: accent.withValues(alpha: 0.7),
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 56,
                      height: 70,
                      decoration: BoxDecoration(
                        color: Colors.black12,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: accent.withValues(alpha: 0.3),
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.person,
                        color: accent.withValues(alpha: 0.5),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final line in _fieldLines)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 5),
                              child: Container(
                                height: 9,
                                width: double.infinity,
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(2),
                                ),
                                alignment: Alignment.centerLeft,
                                padding: const EdgeInsets.only(left: 4),
                                child: Text(
                                  line,
                                  style: TextStyle(
                                    fontSize: 6.5,
                                    color: accent.withValues(alpha: 0.55),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Upload your bio page to replace this sample.',
                  style: TextStyle(
                    fontSize: 10,
                    color: accent.withValues(alpha: 0.65),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InteriorPage extends StatelessWidget {
  const _InteriorPage({required this.nationality, required this.title});

  final DigitalPassportNationality nationality;
  final String title;

  @override
  Widget build(BuildContext context) {
    final accent = DigitalPassportTheme.coverColor(nationality);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFFF7F3EA),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: accent.withValues(alpha: 0.25)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title.toUpperCase(),
              style: TextStyle(
                color: accent,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.1,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(
                    color: accent.withValues(alpha: 0.15),
                    style: BorderStyle.solid,
                  ),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Center(
                  child: Text(
                    'Sample · upload this page when ready',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: accent.withValues(alpha: 0.5),
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VisaPage extends StatelessWidget {
  const _VisaPage({required this.nationality, required this.title});

  final DigitalPassportNationality nationality;
  final String title;

  @override
  Widget build(BuildContext context) {
    final accent = DigitalPassportTheme.coverColor(nationality);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFFF9F5EC),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: accent.withValues(alpha: 0.2)),
      ),
      child: CustomPaint(
        painter: _VisaWatermarkPainter(color: accent.withValues(alpha: 0.06)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: accent.withValues(alpha: 0.75),
                      fontWeight: FontWeight.w600,
                      fontSize: 11,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'VISA / STAMP',
                    style: TextStyle(
                      color: accent.withValues(alpha: 0.45),
                      fontSize: 9,
                      letterSpacing: 1,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: Center(
                  child: Text(
                    'Upload this page when you receive a stamp\nor visa on it.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: accent.withValues(alpha: 0.55),
                      fontSize: 12,
                      height: 1.35,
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

class _VisaWatermarkPainter extends CustomPainter {
  _VisaWatermarkPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    const step = 28.0;
    for (var x = -size.height; x < size.width + size.height; x += step) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x + size.height, size.height),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _VisaWatermarkPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Renders uploaded image or sample for a page slot.
class DigitalPassportPageFace extends StatelessWidget {
  const DigitalPassportPageFace({
    super.key,
    required this.nationality,
    required this.page,
  });

  final DigitalPassportNationality nationality;
  final DigitalPassportPage page;

  @override
  Widget build(BuildContext context) {
    if (page.hasNetworkImage) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: Image.network(
          page.downloadUrl!,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => DigitalPassportSamplePage(
            nationality: nationality,
            page: page,
          ),
          loadingBuilder: (context, child, progress) {
            if (progress == null) return child;
            return const Center(child: CircularProgressIndicator(strokeWidth: 2));
          },
        ),
      );
    }
    return DigitalPassportSamplePage(nationality: nationality, page: page);
  }
}
