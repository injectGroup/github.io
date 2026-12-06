import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/customer_menu_stats.dart';
import 'package:gudgide/core/customer_privacy.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/admin/customer_menu_detail_screen.dart';
import 'package:gudgide/features/admin/staff_private_ai_screen.dart';
import 'package:gudgide/services/customer_directory_service.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/profile_photo_avatar.dart';

/// Staff-facing customer dossier — horizontal menu KPI grid + full-screen detail.
///
/// Why: Same Admin stats language as Home / Staff profile (2-column tiles).
/// Vertical full-width menu rows waste width; tap opens a pushed screen.
class CustomerProfileScreen extends StatefulWidget {
  const CustomerProfileScreen({
    super.key,
    required this.uid,
    required this.canViewPersonalDetails,
    this.service,
    this.auditReason,
    this.session,
    this.openPrivateAi = false,
  });

  final String uid;
  final bool canViewPersonalDetails;
  final CustomerDirectoryService? service;
  final String? auditReason;

  /// When set, staff can open and reply in this member's Private AI thread.
  final SessionState? session;

  /// When true with [session], push Private AI once after the profile mounts.
  final bool openPrivateAi;

  static Future<void> open(
    BuildContext context, {
    required String uid,
    required bool canViewPersonalDetails,
    CustomerDirectoryService? service,
    String? auditReason,
    SessionState? session,
    bool openPrivateAi = false,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CustomerProfileScreen(
          uid: uid,
          canViewPersonalDetails: canViewPersonalDetails,
          service: service,
          auditReason: auditReason,
          session: session,
          openPrivateAi: openPrivateAi,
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
  bool _openedPrivateAi = false;

  @override
  void initState() {
    super.initState();
    _future = _service.loadServiceStats(
      widget.uid,
      reason: widget.auditReason,
    );
    if (widget.openPrivateAi && widget.session != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _openedPrivateAi) return;
        _openedPrivateAi = true;
        unawaited(
          StaffPrivateAiScreen.open(
            context,
            memberUid: widget.uid,
            session: widget.session!,
          ),
        );
      });
    }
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
              session: widget.session,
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
    this.session,
  });

  final CustomerServiceStats stats;
  final bool canViewPersonalDetails;
  final SessionState? session;

  static (GudgideIcon, Color) _chromeFor(String id, ColorScheme scheme) {
    return switch (id) {
      'chat' => (GudgideIcon.navChat, scheme.primary),
      'discover' => (GudgideIcon.navDiscover, GudGideColors.info),
      'journey' => (GudgideIcon.navJourney, GudGideColors.goldBright),
      'workspace' => (GudgideIcon.navWorkspace, scheme.tertiary),
      'profile' => (GudgideIcon.navProfile, GudGideColors.success),
      _ => (GudgideIcon.groups, scheme.primary),
    };
  }

  @override
  Widget build(BuildContext context) {
    final row = stats.row;
    final scheme = Theme.of(context).colorScheme;
    final title = CustomerDisplay.title(
      canViewPersonalDetails: canViewPersonalDetails,
      uid: row.uid,
      fullLegalName: row.fullLegalName.isNotEmpty
          ? row.fullLegalName
          : stats.profile.fullLegalName,
      email: row.email.isNotEmpty ? row.email : stats.profile.email,
      planTier: row.planTier,
      corridor: row.corridor,
      pathway: row.pathway,
    );
    final subtitle = CustomerDisplay.subtitle(
      canViewPersonalDetails: canViewPersonalDetails,
      uid: row.uid,
      email: row.email.isNotEmpty ? row.email : stats.profile.email,
      planTier: row.planTier,
      corridor: row.corridor,
      emailVerified: row.emailVerified,
    );
    final planLabel = CustomerDisplay.planLabel(row.planTier);
    final corridorLabel = CustomerDisplay.corridorLabel(row.corridor);
    final statusLabel =
        row.accountStatus.trim().isEmpty ? 'active' : row.accountStatus.trim();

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
            'Menu stats use the Admin KPI grid. Tap a tile for the full '
            'detail screen'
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
          photoUrl: row.profilePhotoUrl.trim().isNotEmpty
              ? row.profilePhotoUrl
              : stats.profile.profilePhotoUrl,
          identityPercent: row.identityLevel.clamp(0, 100),
        ),
        if (session != null) ...[
          const SizedBox(height: 12),
          AppSectionCard(
            title: 'Private AI',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Open this member’s Private AI thread and reply on the '
                  'team lane — same as posting in Lounge or Journey chats.',
                  style: GudGideChromeText.description(context),
                ),
                const SizedBox(height: 12),
                FilledButton.tonal(
                  onPressed: () {
                    final corridor = row.corridor.trim().toUpperCase() == 'NG'
                        ? 'NG'
                        : 'UK';
                    StaffPrivateAiScreen.open(
                      context,
                      memberUid: row.uid,
                      session: session!,
                      corridor: corridor,
                    );
                  },
                  child: const Text('Open Private AI'),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
        Text(
          'MENU STATS',
          style: GudGideChromeText.sectionTitle(context),
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            const gap = 12.0;
            final half = (constraints.maxWidth - gap) / 2;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final menu in menus)
                  SizedBox(
                    width: half,
                    child: Builder(
                      builder: (context) {
                        final chrome = _chromeFor(menu.id, scheme);
                        return _MenuKpiTile(
                          icon: chrome.$1,
                          accent: chrome.$2,
                          label: menu.title,
                          value: menu.headline,
                          detail: menu.detail,
                          // Why: Profile/Plan account stats always stay on the
                          // tile (wrap); other menus keep a compact strip of 3.
                          subStats: menu.id == 'profile'
                              ? menu.subStats
                                  .where(
                                    (s) =>
                                        s.section == 'Account' &&
                                        const {
                                          'Plan',
                                          'Corridor',
                                          'Identity completion',
                                          'Status',
                                          'Email verified',
                                        }.contains(s.label),
                                  )
                                  .toList()
                              : menu.subStats.take(3).toList(),
                          wrapSubStats: menu.id == 'profile',
                          onTap: () => CustomerMenuDetailScreen.open(
                            context,
                            menu: menu,
                            stats: stats,
                            canViewPersonalDetails: canViewPersonalDetails,
                          ),
                        );
                      },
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

/// Half-width KPI tile — mirrors Staff / Dashboard stats (not a vertical list row).
class _MenuKpiTile extends StatelessWidget {
  const _MenuKpiTile({
    required this.icon,
    required this.accent,
    required this.label,
    required this.value,
    required this.detail,
    required this.subStats,
    required this.onTap,
    this.wrapSubStats = false,
  });

  final GudgideIcon icon;
  final Color accent;
  final String label;
  final String value;
  final String detail;
  final List<CustomerMenuSubStat> subStats;
  final VoidCallback onTap;

  /// When true, key sub-stats wrap so Plan/account details stay readable.
  final bool wrapSubStats;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    alignment: Alignment.center,
                    child: AppIcon(icon, size: 18, color: accent),
                  ),
                  const Spacer(),
                  AppIcon(
                    GudgideIcon.chevronRight,
                    size: 16,
                    color: scheme.onSurfaceVariant,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                label,
                style: textTheme.labelMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                detail,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.25,
                ),
              ),
              if (subStats.isNotEmpty) ...[
                const SizedBox(height: 10),
                if (wrapSubStats)
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final s in subStats)
                        SizedBox(
                          width: 96,
                          child: _MiniSubStat(
                            label: s.label,
                            value: s.value,
                          ),
                        ),
                    ],
                  )
                else
                  // Why: compact menus keep a single horizontal strip.
                  Row(
                    children: [
                      for (var i = 0; i < subStats.length; i++) ...[
                        if (i > 0) const SizedBox(width: 6),
                        Expanded(
                          child: _MiniSubStat(
                            label: subStats[i].label,
                            value: subStats[i].value,
                          ),
                        ),
                      ],
                    ],
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniSubStat extends StatelessWidget {
  const _MiniSubStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontSize: 10,
            ),
          ),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w800),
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // Why: cream wash + dark onSurface was cream-on-cream — force light tokens.
    return GudGideTheme.forceLightSurface(
      context: context,
      child: Builder(
        builder: (context) {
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
                    GudGideColors.accentCream.withValues(
                      alpha: isDark ? 0.9 : 0.55,
                    ),
                    scheme.surfaceContainerLow,
                    GudGideColors.tertiaryContainerLight.withValues(
                      alpha: isDark ? 0.65 : 0.35,
                    ),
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
                  // Why: status chips sit in a horizontal wrap — not a vertical stack.
                  // Why: Plan + corridor + identity + status always show — never an
                  // opaque member code. "Identity %" is completion, not a customer id.
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _Chip(label: 'Plan $planLabel'),
                      _Chip(label: 'Corridor $corridorLabel'),
                      _Chip(label: 'Identity $identityPercent%'),
                      _Chip(label: 'Status $statusLabel'),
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
        },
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
