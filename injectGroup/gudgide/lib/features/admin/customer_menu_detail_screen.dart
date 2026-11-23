import 'package:flutter/material.dart';
import 'package:gudgide/core/customer_menu_stats.dart';
import 'package:gudgide/core/customer_privacy.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/services/customer_directory_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';

/// Full-screen menu detail — horizontal summary strip, then section grids.
///
/// Why: Matches Admin analytics pattern (summary KPIs across the width first),
/// not a tall stack of vertical list rows.
class CustomerMenuDetailScreen extends StatelessWidget {
  const CustomerMenuDetailScreen({
    super.key,
    required this.menu,
    required this.stats,
    required this.canViewPersonalDetails,
  });

  final CustomerMenuStats menu;
  final CustomerServiceStats stats;
  final bool canViewPersonalDetails;

  static Future<void> open(
    BuildContext context, {
    required CustomerMenuStats menu,
    required CustomerServiceStats stats,
    required bool canViewPersonalDetails,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CustomerMenuDetailScreen(
          menu: menu,
          stats: stats,
          canViewPersonalDetails: canViewPersonalDetails,
        ),
      ),
    );
  }

  static const _relocLabels = <String, String>{
    'highestQualification': 'Highest qualification',
    'institution': 'Institution',
    'course': 'Course',
    'grade': 'Grade',
    'jobTitle': 'Job title',
    'yearsExperience': 'Years experience',
    'salaryAmount': 'Salary amount',
    'salaryCurrency': 'Salary currency',
    'targetJob': 'Target job',
    'englishScore': 'English score',
    'professionalBody': 'Professional body',
    'fundingSource': 'Funding source',
    'openToOtherDestinations': 'Open to other destinations',
    'timelineNote': 'Timeline note',
    'otherNote': 'Other note',
  };

  @override
  Widget build(BuildContext context) {
    final sections = <String, List<CustomerMenuSubStat>>{};
    for (final s in menu.subStats) {
      final key = s.section.isEmpty ? 'Overview' : s.section;
      sections.putIfAbsent(key, () => []).add(s);
    }
    // Lead with up to 3 headline sub-stats across the width.
    final summary = menu.subStats.take(3).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text('${menu.title} · member stats'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          AppSectionIntro(
            title: menu.headline,
            child: Text(
              [
                menu.detail,
                if (!canViewPersonalDetails)
                  'Anonymised view — contact and ID values stay hidden.',
                if (canViewPersonalDetails && menu.id == 'profile')
                  'Personal registration fields are visible below.',
              ].join('\n'),
            ),
          ),
          if (summary.isNotEmpty) ...[
            Text(
              'SUMMARY',
              style: GudGideChromeText.sectionTitle(context),
            ),
            const SizedBox(height: 8),
            LayoutBuilder(
              builder: (context, constraints) {
                const gap = 10.0;
                final n = summary.length;
                final tileW = (constraints.maxWidth - gap * (n - 1)) / n;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final s in summary)
                      SizedBox(
                        width: tileW,
                        child: _SummaryKpi(
                          label: s.label,
                          value: s.value,
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 16),
          ],
          for (final entry in sections.entries) ...[
            Text(
              entry.key.toUpperCase(),
              style: GudGideChromeText.sectionTitle(context),
            ),
            const SizedBox(height: 8),
            LayoutBuilder(
              builder: (context, constraints) {
                const gap = 10.0;
                final half = (constraints.maxWidth - gap) / 2;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final row in entry.value)
                      SizedBox(
                        width: half,
                        child: _SummaryKpi(
                          label: row.label,
                          value: row.value,
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 16),
          ],
          if (menu.id == 'journey' && stats.relocationProfile.isNotEmpty) ...[
            Text(
              'RELOCATION GAPS',
              style: GudGideChromeText.sectionTitle(context),
            ),
            const SizedBox(height: 8),
            AppSectionCard(
              title: 'Journey companion',
              child: Column(
                children: [
                  for (final e in stats.relocationProfile.entries)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: Text(_relocLabels[e.key] ?? e.key),
                      subtitle: Text(e.value),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (menu.id == 'profile' && canViewPersonalDetails) ...[
            Text(
              'PERSONAL REGISTRATION',
              style: GudGideChromeText.sectionTitle(context),
            ),
            const SizedBox(height: 8),
            AppSectionCard(
              title: 'Contact & identity',
              child: Column(
                children: [
                  _kv('Legal name', stats.profile.fullLegalName),
                  _kv('Email', stats.profile.email),
                  _kv('Phone (UK)', stats.profile.phoneUk),
                  _kv('Phone (NG)', stats.profile.phoneNg),
                  _kv('Address (UK)', stats.profile.ukFullAddress),
                  _kv('Address (NG)', stats.profile.ngFullAddress),
                  _kv('NIN', stats.profile.nin),
                  _kv('Passport', stats.profile.passportNumber),
                  _kv('UK ID', stats.profile.ukIdNumber),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (menu.id == 'profile')
            AppSectionCard(
              title: 'Member code',
              child: _kv('Opaque code', customerOpaqueCode(stats.row.uid)),
            ),
        ],
      ),
    );
  }

  Widget _kv(String label, String value) {
    final v = value.trim().isEmpty ? '—' : value.trim();
    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(label),
      subtitle: Text(v),
    );
  }
}

class _SummaryKpi extends StatelessWidget {
  const _SummaryKpi({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: textTheme.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
