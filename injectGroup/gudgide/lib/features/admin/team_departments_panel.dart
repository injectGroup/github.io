import 'package:flutter/material.dart';
import 'package:gudgide/core/org_departments.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/widgets/app_section_card.dart';

/// Read-only org chart: departments and squads used on invites / Staff ID.
class TeamDepartmentsPanel extends StatelessWidget {
  const TeamDepartmentsPanel({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionIntro(
          title: 'Departments catalog',
          child: Text(
            'Canonical company structure for staff invites and Staff ID — '
            'not a live org chart. Full Organization hub (live roster, '
            'meetings, targets, promotions) stays behind the Organization flag.',
            style: GudGideChromeText.description(context),
          ),
        ),
        for (final dept in GudGideOrg.departments)
          AppSectionCard(
            title: dept.label,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  dept.owns,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  'Admin surface: ${dept.adminSurface}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                Text('Teams', style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: 4),
                for (final team in dept.teams)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: Text(team.label),
                    subtitle: Text(team.blurb),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
