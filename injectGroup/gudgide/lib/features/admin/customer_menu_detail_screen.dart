import 'package:flutter/material.dart';
import 'package:gudgide/core/customer_menu_stats.dart';
import 'package:gudgide/core/customer_privacy.dart';
import 'package:gudgide/services/customer_directory_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';

/// Full-screen menu detail for one shell tab (Chat · Discover · …).
///
/// Why: Ops briefing opens as a real screen — not a popup — so staff can
/// scroll summaries and key details without losing the dossier underneath.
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
          for (final entry in sections.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: AppSectionCard(
                title: entry.key,
                child: Column(
                  children: [
                    for (final row in entry.value)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: Text(row.label),
                        trailing: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 160),
                          child: Text(
                            row.value,
                            textAlign: TextAlign.end,
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          if (menu.id == 'journey' && stats.relocationProfile.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: AppSectionCard(
                title: 'Relocation gaps (Journey companion)',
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
            ),
          if (menu.id == 'profile' && canViewPersonalDetails)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: AppSectionCard(
                title: 'Personal registration',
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
            ),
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
