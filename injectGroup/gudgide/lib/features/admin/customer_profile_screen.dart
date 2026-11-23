import 'package:flutter/material.dart';
import 'package:gudgide/core/customer_menu_stats.dart';
import 'package:gudgide/core/customer_privacy.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/admin/customer_menu_detail_screen.dart';
import 'package:gudgide/services/customer_directory_service.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/profile_photo_avatar.dart';

/// Staff-facing customer dossier — five menu stats with inline sub-stats.
///
/// Why: Ops scan Chat · Discover · Journey · Workspace · Profile stats on one
/// screen, then open a **full screen** for key details (not a popup).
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

  void _openMenu(BuildContext context, CustomerMenuStats menu) {
    CustomerMenuDetailScreen.open(
      context,
      menu: menu,
      stats: stats,
      canViewPersonalDetails: canViewPersonalDetails,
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
            'Menu stats below show key sub-stats. Tap a menu to open its '
            'detail screen for summaries and key fields'
            '${canViewPersonalDetails ? '.' : ' (anonymised where needed).'}',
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
        const SizedBox(height: 20),
        Text(
          'Menu stats',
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
        for (final menu in menus) ...[
          _MenuStatBlock(
            icon: _iconFor(menu.id),
            menu: menu,
            onOpen: () => _openMenu(context, menu),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

/// One menu: headline + visible sub-stats; tap opens a full detail screen.
class _MenuStatBlock extends StatelessWidget {
  const _MenuStatBlock({
    required this.icon,
    required this.menu,
    required this.onOpen,
  });

  final GudgideIcon icon;
  final CustomerMenuStats menu;
  final VoidCallback onOpen;

  /// Key sub-stats shown on the dossier (full list lives on the detail screen).
  List<CustomerMenuSubStat> get _preview {
    if (menu.subStats.length <= 6) return menu.subStats;
    // Prefer one from each section first, then fill.
    final seen = <String>{};
    final picked = <CustomerMenuSubStat>[];
    for (final s in menu.subStats) {
      final sec = s.section.isEmpty ? '_' : s.section;
      if (seen.add(sec)) picked.add(s);
      if (picked.length >= 6) break;
    }
    for (final s in menu.subStats) {
      if (picked.length >= 6) break;
      if (!picked.contains(s)) picked.add(s);
    }
    return picked;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final preview = _preview;

    return Material(
      color: scheme.surface,
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  AppIcon(icon, size: 22, color: scheme.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      menu.title,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Text(
                    menu.headline,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(width: 4),
                  AppIcon(
                    GudgideIcon.chevronRight,
                    size: 18,
                    color: scheme.onSurfaceVariant,
                  ),
                ],
              ),
              if (menu.detail.trim().isNotEmpty) ...[
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.only(left: 32),
                  child: Text(
                    menu.detail,
                    style: textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.3,
                    ),
                  ),
                ),
              ],
              if (preview.isNotEmpty) ...[
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.only(left: 32),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final s in preview)
                        _SubStatChip(label: s.label, value: s.value),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Divider(
                height: 1,
                color: scheme.outlineVariant.withValues(alpha: 0.6),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SubStatChip extends StatelessWidget {
  const _SubStatChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
        ],
      ),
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
