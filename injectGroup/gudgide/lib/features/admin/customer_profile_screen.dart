import 'package:flutter/material.dart';
import 'package:gudgide/core/customer_menu_stats.dart';
import 'package:gudgide/core/customer_privacy.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/services/customer_directory_service.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/app_sheet_header.dart';
import 'package:gudgide/widgets/profile_photo_avatar.dart';

/// Staff-facing customer dossier — five shell-menu scorecards with drill-in.
///
/// Why: Ops need scannable Chat · Discover · Journey · Workspace · Profile
/// context before HITL calls. PII stays privilege-gated; anonymised “on file”
/// flags cover identity presence without leaking values.
class CustomerProfileScreen extends StatefulWidget {
  const CustomerProfileScreen({
    super.key,
    required this.uid,
    required this.canViewPersonalDetails,
    this.service,
    this.auditReason,
  });

  final String uid;
  final bool canViewPersonalDetails;
  final CustomerDirectoryService? service;
  final String? auditReason;

  static Future<void> open(
    BuildContext context, {
    required String uid,
    required bool canViewPersonalDetails,
    CustomerDirectoryService? service,
    String? auditReason,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CustomerProfileScreen(
          uid: uid,
          canViewPersonalDetails: canViewPersonalDetails,
          service: service,
          auditReason: auditReason,
        ),
      ),
    );
  }

  @override
  State<CustomerProfileScreen> createState() => _CustomerProfileScreenState();
}

class _CustomerProfileScreenState extends State<CustomerProfileScreen> {
  late final CustomerDirectoryService _service =
      widget.service ?? CustomerDirectoryService();
  late Future<CustomerServiceStats?> _future;

  @override
  void initState() {
    super.initState();
    _future = _service.loadServiceStats(
      widget.uid,
      reason: widget.auditReason,
    );
  }

  Future<void> _refresh() async {
    setState(
      () => _future = _service.loadServiceStats(
        widget.uid,
        reason: widget.auditReason,
      ),
    );
    await _future;
  }

  @override
  Widget build(BuildContext context) {
    final canPii = widget.canViewPersonalDetails;
    return Scaffold(
      appBar: AppBar(
        title: Text(canPii ? 'Customer profile' : 'Customer ops profile'),
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: FutureBuilder<CustomerServiceStats?>(
          future: _future,
          builder: (context, snap) {
            if (snap.hasError) {
              final err = snap.error;
              final hint = err is CustomerDirectoryException
                  ? err.staffHint
                  : '$err';
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  AppSectionCard(
                    title: 'Could not load customer',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(hint),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: _refresh,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            }
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final stats = snap.data;
            if (stats == null) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: const [Text('Customer not found')],
              );
            }
            return _CustomerProfileBody(
              stats: stats,
              canViewPersonalDetails: canPii,
            );
          },
        ),
      ),
    );
  }
}

class _CustomerProfileBody extends StatelessWidget {
  const _CustomerProfileBody({
    required this.stats,
    required this.canViewPersonalDetails,
  });

  final CustomerServiceStats stats;
  final bool canViewPersonalDetails;

  GudgideIcon _iconFor(String id) => switch (id) {
        'chat' => GudgideIcon.navChat,
        'discover' => GudgideIcon.navDiscover,
        'journey' => GudgideIcon.navJourney,
        'workspace' => GudgideIcon.navWorkspace,
        'profile' => GudgideIcon.navProfile,
        _ => GudgideIcon.groups,
      };

  void _openMenu(
    BuildContext context,
    CustomerMenuStats menu,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => _MenuDetailSheet(
        menu: menu,
        stats: stats,
        canViewPersonalDetails: canViewPersonalDetails,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final row = stats.row;
    final title = CustomerDisplay.title(
      canViewPersonalDetails: canViewPersonalDetails,
      uid: row.uid,
      fullLegalName: row.fullLegalName,
      email: row.email,
    );
    final subtitle = CustomerDisplay.subtitle(
      canViewPersonalDetails: canViewPersonalDetails,
      uid: row.uid,
      email: row.email,
      planTier: row.planTier,
      corridor: row.corridor,
      emailVerified: row.emailVerified,
    );
    final planLabel = row.planTier == 'plus' ? 'Plus' : 'Free';
    final corridorLabel =
        row.corridor.isEmpty ? '—' : row.corridor.toUpperCase();
    final statusLabel =
        row.accountStatus.isEmpty ? 'active' : row.accountStatus;

    final menus = CustomerMenuStatsBuilder.fromPayload(
      menus: stats.menusRaw,
      openFlags: stats.openFlags,
      openEscalations: stats.openEscalations,
      openFeedback: stats.openFeedback,
      workspaceStreak: stats.workspaceStreak,
      workspaceFallingBehind: stats.workspaceFallingBehind,
      reputationPoints: stats.reputationPoints,
      identityLevel: row.identityLevel,
      planTier: row.planTier,
      corridor: row.corridor,
      journeyActiveStageId: stats.journeyActiveStageId,
      journeyPathway: stats.journeyPathway,
      journeyReadiness: stats.journeyReadiness,
      relocationGapCount: stats.relocationProfile.length,
      emailVerified: row.emailVerified,
      banStrikes: row.banStrikes,
      banned: row.banned,
      accountStatus: row.accountStatus,
    );

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        AppSectionIntro(
          title: canViewPersonalDetails
              ? 'Full registration access'
              : 'Ops-safe view (App Store privacy)',
          child: Text(
            canViewPersonalDetails
                ? 'Tap a menu card for submenu stats. Personal registration '
                    'fields are visible — treat them as confidential.'
                : 'Five menu scorecards summarise product usage. Tap for '
                    'anonymised detail. Contact and ID values stay hidden '
                    'without PII privilege.',
            style: GudGideChromeText.description(context),
          ),
        ),
        _CustomerHeroCard(
          title: title,
          subtitle: subtitle,
          planLabel: planLabel,
          corridorLabel: corridorLabel,
          statusLabel: statusLabel,
          banned: row.banned,
          canViewPersonalDetails: canViewPersonalDetails,
          photoUrl: row.profilePhotoUrl,
          identityPercent: row.identityLevel.clamp(0, 100),
        ),
        const SizedBox(height: 16),
        Text(
          'Menus',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 4),
        Text(
          'Chat · Discover · Journey · Workspace · Profile',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final gap = 10.0;
            final half = (constraints.maxWidth - gap) / 2;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final menu in menus)
                  SizedBox(
                    width: menu.id == 'journey' || menu.id == 'profile'
                        ? constraints.maxWidth
                        : half,
                    child: _MenuScorecard(
                      icon: _iconFor(menu.id),
                      menu: menu,
                      onTap: () => _openMenu(context, menu),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _MenuScorecard extends StatelessWidget {
  const _MenuScorecard({
    required this.icon,
    required this.menu,
    required this.onTap,
  });

  final GudgideIcon icon;
  final CustomerMenuStats menu;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: 0.55),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: scheme.secondaryContainer,
                child: AppIcon(
                  icon,
                  size: 22,
                  color: scheme.onSecondaryContainer,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      menu.title,
                      style: textTheme.labelLarge?.copyWith(
                        color: scheme.onSurfaceVariant,
                        letterSpacing: 0.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      menu.headline,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      menu.detail,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              AppIcon(
                GudgideIcon.chevronRight,
                size: 18,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MenuDetailSheet extends StatelessWidget {
  const _MenuDetailSheet({
    required this.menu,
    required this.stats,
    required this.canViewPersonalDetails,
  });

  final CustomerMenuStats menu;
  final CustomerServiceStats stats;
  final bool canViewPersonalDetails;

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
    final scheme = Theme.of(context).colorScheme;
    final sections = <String, List<CustomerMenuSubStat>>{};
    for (final s in menu.subStats) {
      final key = s.section.isEmpty ? 'Overview' : s.section;
      sections.putIfAbsent(key, () => []).add(s);
    }

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      minChildSize: 0.4,
      maxChildSize: 0.94,
      builder: (context, scrollController) {
        return Material(
          color: scheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          clipBehavior: Clip.antiAlias,
          child: ListView(
            controller: scrollController,
            padding: const EdgeInsets.only(bottom: 28),
            children: [
              AppSheetHeader(
                title: '${menu.title} stats',
                subtitle: menu.detail,
                onBack: () => Navigator.of(context).maybePop(),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  canViewPersonalDetails
                      ? 'Submenu stats · personal fields visible where relevant'
                      : 'Submenu stats · anonymised where contact/ID would appear',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
              ),
              for (final entry in sections.entries)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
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
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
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
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: AppSectionCard(
                    title: 'Personal registration',
                    child: Column(
                      children: [
                        _piiRow('Legal name', stats.profile.fullLegalName),
                        _piiRow('Email', stats.profile.email),
                        _piiRow('Phone (UK)', stats.profile.phoneUk),
                        _piiRow('Phone (NG)', stats.profile.phoneNg),
                        _piiRow('Address (UK)', stats.profile.ukFullAddress),
                        _piiRow('Address (NG)', stats.profile.ngFullAddress),
                        _piiRow('NIN', stats.profile.nin),
                        _piiRow('Passport', stats.profile.passportNumber),
                        _piiRow('UK ID', stats.profile.ukIdNumber),
                      ],
                    ),
                  ),
                ),
              if (menu.id == 'profile')
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: AppSectionCard(
                    title: 'Member code',
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: const Text('Opaque code'),
                      subtitle: Text(customerOpaqueCode(stats.row.uid)),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _piiRow(String label, String value) {
    final v = value.trim().isEmpty ? '—' : value.trim();
    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(label),
      subtitle: Text(v),
    );
  }
}

class _CustomerHeroCard extends StatelessWidget {
  const _CustomerHeroCard({
    required this.title,
    required this.subtitle,
    required this.planLabel,
    required this.corridorLabel,
    required this.statusLabel,
    required this.banned,
    required this.canViewPersonalDetails,
    required this.photoUrl,
    required this.identityPercent,
  });

  final String title;
  final String subtitle;
  final String planLabel;
  final String corridorLabel;
  final String statusLabel;
  final bool banned;
  final bool canViewPersonalDetails;
  final String photoUrl;
  final int identityPercent;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              GudGideColors.accentCream.withValues(alpha: 0.55),
              scheme.surfaceContainerLowest,
              GudGideColors.tertiaryContainerLight.withValues(alpha: 0.35),
            ],
          ),
        ),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Customer overview',
                        style: textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.35,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        title,
                        style: textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        subtitle,
                        style: textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                if (canViewPersonalDetails)
                  ProfilePhotoAvatar(photoUrl: photoUrl, radius: 30)
                else
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: scheme.surfaceContainerHighest,
                    child: AppIcon(
                      GudgideIcon.groups,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _Chip(label: planLabel),
                _Chip(label: corridorLabel),
                _Chip(label: statusLabel),
                _Chip(label: 'ID $identityPercent%'),
                if (banned)
                  _Chip(
                    label: 'Banned',
                    foreground: scheme.onErrorContainer,
                    background: scheme.errorContainer,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: identityPercent / 100,
                minHeight: 8,
                backgroundColor: scheme.surfaceContainerHighest,
                color: GudGideColors.goldBright,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    this.foreground,
    this.background,
  });

  final String label;
  final Color? foreground;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: background ?? scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: foreground ?? scheme.onSecondaryContainer,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}
