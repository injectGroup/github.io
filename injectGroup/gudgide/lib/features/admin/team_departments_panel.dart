import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/admin_privileges.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/org_departments.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/admin/admin_console_tab.dart';
import 'package:gudgide/features/admin/admin_focus.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/app_section_card.dart';

/// Read-only org catalog: departments and squads used on invites / Staff ID.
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
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => AdminFocus.request(
              const AdminFocusTarget(
                tab: AdminConsoleTab.team,
                module: 'invites',
              ),
            ),
            icon: const AppIcon(GudgideIcon.groups, size: 18),
            label: const Text('Go to Invites'),
          ),
        ),
        const SizedBox(height: 4),
        for (final dept in GudGideOrg.departments) ...[
          _DepartmentCatalogCard(department: dept),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}

class _DepartmentCatalogCard extends StatelessWidget {
  const _DepartmentCatalogCard({required this.department});

  final OrgDepartment department;

  GudgideIcon get _surfaceIcon {
    final surface = department.adminSurface.toLowerCase();
    if (surface.startsWith('safety')) return GudgideIcon.shield;
    if (surface.startsWith('knowledge')) return GudgideIcon.document;
    if (surface.startsWith('dashboard')) return GudgideIcon.home;
    if (surface.startsWith('partners')) return GudgideIcon.handshake;
    if (surface.startsWith('insights')) return GudgideIcon.insights;
    if (surface.startsWith('team')) return GudgideIcon.groups;
    if (surface.startsWith('ops')) return GudgideIcon.lock;
    return GudgideIcon.folder;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pack = department.suggestedPrivilegePackId == null
        ? null
        : AdminPrivilegePacks.byId(department.suggestedPrivilegePackId!);

    return AppSectionCard(
      title: department.label,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: AppIcon(
                  _surfaceIcon,
                  size: 22,
                  color: scheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  department.owns,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _MetaChip(
                icon: GudgideIcon.home,
                label: 'Admin · ${department.adminSurface}',
              ),
              if (pack != null)
                _MetaChip(
                  icon: GudgideIcon.lock,
                  label: 'Pack · ${pack.label}',
                  emphasize: true,
                ),
              _MetaChip(
                icon: GudgideIcon.groups,
                label:
                    '${department.teams.length} team${department.teams.length == 1 ? '' : 's'}',
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'Teams',
            style: theme.textTheme.labelLarge?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < department.teams.length; i++) ...[
            if (i > 0) const SizedBox(height: 6),
            _TeamRow(team: department.teams[i]),
          ],
        ],
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({
    required this.icon,
    required this.label,
    this.emphasize = false,
  });

  final GudgideIcon icon;
  final String label;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = emphasize
        ? scheme.tertiaryContainer.withValues(alpha: 0.7)
        : scheme.surfaceContainerHighest.withValues(alpha: 0.9);
    final fg = emphasize ? scheme.onTertiaryContainer : scheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(icon, size: 14, color: fg),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: fg,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }
}

class _TeamRow extends StatelessWidget {
  const _TeamRow({required this.team});

  final OrgTeam team;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
        border: Border(
          left: BorderSide(color: scheme.primary.withValues(alpha: 0.55), width: 3),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              team.label,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              team.blurb,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
