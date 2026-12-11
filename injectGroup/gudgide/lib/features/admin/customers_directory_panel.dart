import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/customer_privacy.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/admin/country_launch_panel.dart';
import 'package:gudgide/features/admin/customer_profile_screen.dart';
import 'package:gudgide/services/admin_member_directory.dart';
import 'package:gudgide/services/customer_directory_service.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/profile_photo_avatar.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// Admin Customers directory — company stats + tappable summary cards.
class CustomersDirectoryPanel extends StatefulWidget {
  const CustomersDirectoryPanel({
    super.key,
    required this.canViewPersonalDetails,
    this.service,
    this.memberDirectory,
    this.initialOpenUid,
    this.initialOpenPrivateAi = false,
    this.session,
  });

  final bool canViewPersonalDetails;
  final CustomerDirectoryService? service;
  final AdminMemberDirectory? memberDirectory;

  /// When set (deep link), open this customer once after first frame.
  final String? initialOpenUid;

  /// When true with [initialOpenUid], also push that member's Private AI.
  final bool initialOpenPrivateAi;

  /// Enables Open Private AI on the customer dossier.
  final SessionState? session;

  @override
  State<CustomersDirectoryPanel> createState() =>
      _CustomersDirectoryPanelState();
}

enum _CustomerClassFilter {
  all,
  subscribed,
  free,
  emailVerified,
  emailUnverified,
  banned,
  corridorNg,
  corridorUk,
  identityComplete,
  identityIncomplete,
  hasStrikes,
  accountActive,
  accountOther,
}

enum _CustomerViewMode { grid, list }

class _CustomersDirectoryPanelState extends State<CustomersDirectoryPanel> {
  late final CustomerDirectoryService _service =
      widget.service ?? CustomerDirectoryService();
  late final AdminMemberDirectory _members =
      widget.memberDirectory ?? AdminMemberDirectory();
  final _search = TextEditingController();
  String? _openedDeepLinkUid;
  _CustomerClassFilter _classFilter = _CustomerClassFilter.all;
  _CustomerViewMode _viewMode = _CustomerViewMode.grid;
  late Future<_CustomerCompanyStats> _statsFuture;
  /// Why: stable Future so search/filter rebuilds do not re-hit listCustomersSafe
  /// or recreate a single-subscription stream under StreamBuilder.
  late Future<List<CustomerDirectoryRow>> _directoryFuture;

  @override
  void initState() {
    super.initState();
    _statsFuture = _loadStats();
    _directoryFuture = _service.listDirectory(limit: 50);
    _scheduleDeepLinkOpen();
  }

  @override
  void didUpdateWidget(covariant CustomersDirectoryPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    final uid = widget.initialOpenUid?.trim() ?? '';
    final oldUid = oldWidget.initialOpenUid?.trim() ?? '';
    final paiChanged =
        widget.initialOpenPrivateAi != oldWidget.initialOpenPrivateAi;
    if (uid.isNotEmpty && (uid != oldUid || paiChanged)) {
      _openedDeepLinkUid = null;
      _scheduleDeepLinkOpen();
    }
  }

  void _scheduleDeepLinkOpen() {
    final openUid = widget.initialOpenUid?.trim();
    if (openUid == null || openUid.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _openedDeepLinkUid == openUid) return;
      _openedDeepLinkUid = openUid;
      _openProfile(
        openUid,
        openPrivateAi: widget.initialOpenPrivateAi,
      );
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<_CustomerCompanyStats> _loadStats() async {
    final total = await _members.countUsers();
    final plus = await _members.countUsers(planTier: 'plus');
    final verified = await _members.countUsers(emailVerified: true);
    return _CustomerCompanyStats(
      registrations: total,
      plus: plus,
      free: (total - plus).clamp(0, total),
      emailVerified: verified,
    );
  }

  Future<void> _refresh() async {
    setState(() {
      _statsFuture = _loadStats();
      _directoryFuture = _service.listDirectory(limit: 50);
    });
    await Future.wait([_statsFuture, _directoryFuture]);
  }

  void _openProfile(String uid, {bool openPrivateAi = false}) {
    CustomerProfileScreen.open(
      context,
      uid: uid,
      canViewPersonalDetails: widget.canViewPersonalDetails,
      service: _service,
      auditReason: 'Opened from Customers directory',
      session: widget.session,
      openPrivateAi: openPrivateAi,
    );
  }

  Future<void> _runEmailOpen() async {
    final q = _search.text.trim();
    if (q.isEmpty) return;
    if (!widget.canViewPersonalDetails) {
      if (!mounted) return;
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Staff search is code/filter only. Email lookup is super-admin.',
          ),
        ),
      );
      return;
    }
    if (!q.contains('@')) {
      // Local filter only — no callable when browsing by code/name.
      return;
    }
    final row = await _service.byEmail(q);
    if (!mounted) return;
    if (row == null) {
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No customer with that email')),
      );
      return;
    }
    _openProfile(row.uid);
  }

  List<CustomerDirectoryRow> _filterRows(
    List<CustomerDirectoryRow> rows,
    String query,
    bool canPii,
  ) {
    Iterable<CustomerDirectoryRow> out = rows;
    out = out.where(_matchesClassFilter);
    if (query.isNotEmpty) {
      out = out.where((r) {
        if (canPii) {
          return r.email.contains(query) ||
              r.fullLegalName.toLowerCase().contains(query) ||
              r.opaqueCode().toLowerCase().contains(query) ||
              r.pathway.toLowerCase().contains(query) ||
              r.corridor.contains(query) ||
              r.planTier.contains(query) ||
              r.accountStatus.toLowerCase().contains(query);
        }
        return r.opaqueCode().toLowerCase().contains(query) ||
            r.corridor.contains(query) ||
            r.planTier.contains(query) ||
            r.pathway.toLowerCase().contains(query) ||
            r.accountStatus.toLowerCase().contains(query);
      });
    }
    return out.toList();
  }

  bool _matchesClassFilter(CustomerDirectoryRow r) {
    switch (_classFilter) {
      case _CustomerClassFilter.all:
        return true;
      case _CustomerClassFilter.subscribed:
        return r.planTier == 'plus';
      case _CustomerClassFilter.free:
        return r.planTier != 'plus';
      case _CustomerClassFilter.emailVerified:
        return r.emailVerified;
      case _CustomerClassFilter.emailUnverified:
        return !r.emailVerified;
      case _CustomerClassFilter.banned:
        return r.banned;
      case _CustomerClassFilter.corridorNg:
        return r.corridor == 'ng' || r.corridor == 'nigeria';
      case _CustomerClassFilter.corridorUk:
        return r.corridor == 'uk' || r.corridor == 'gb';
      case _CustomerClassFilter.identityComplete:
        return r.identityLevel >= 100;
      case _CustomerClassFilter.identityIncomplete:
        return r.identityLevel < 100;
      case _CustomerClassFilter.hasStrikes:
        return r.banStrikes > 0;
      case _CustomerClassFilter.accountActive:
        final s = r.accountStatus.trim().toLowerCase();
        return s.isEmpty || s == 'active';
      case _CustomerClassFilter.accountOther:
        final s = r.accountStatus.trim().toLowerCase();
        return s.isNotEmpty && s != 'active';
    }
  }

  String _classFilterLabel(_CustomerClassFilter f) => switch (f) {
        _CustomerClassFilter.all => 'All members',
        _CustomerClassFilter.subscribed => 'Subscribed (Plus)',
        _CustomerClassFilter.free => 'Free plan',
        _CustomerClassFilter.emailVerified => 'Email verified',
        _CustomerClassFilter.emailUnverified => 'Email unverified',
        _CustomerClassFilter.banned => 'Banned',
        _CustomerClassFilter.corridorNg => 'Corridor · Nigeria',
        _CustomerClassFilter.corridorUk => 'Corridor · UK',
        _CustomerClassFilter.identityComplete => 'Identity complete',
        _CustomerClassFilter.identityIncomplete => 'Identity incomplete',
        _CustomerClassFilter.hasStrikes => 'Has strikes',
        _CustomerClassFilter.accountActive => 'Account active',
        _CustomerClassFilter.accountOther => 'Account other status',
      };

  @override
  Widget build(BuildContext context) {
    final canPii = widget.canViewPersonalDetails;
    final scheme = Theme.of(context).colorScheme;

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          AppSectionIntro(
            title: 'Customers',
            child: Text(
              canPii
                  ? 'Directory of all members. Open a profile for personal '
                      'registration detail and per-service stats.'
                  : 'Ops directory for App Store privacy: staff see plan, '
                      'corridor, journey, and safety stats — not personal '
                      'registration fields. Super admin retains full access.',
              style: GudGideChromeText.description(context),
            ),
          ),
          FutureBuilder<_CustomerCompanyStats>(
            future: _statsFuture,
            builder: (context, snap) {
              final s = snap.data;
              if (s == null) {
                return const SizedBox(
                  height: 72,
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final verifiedFrac = s.registrations == 0
                  ? 0.0
                  : s.emailVerified / s.registrations;
              final plusFrac =
                  s.registrations == 0 ? 0.0 : s.plus / s.registrations;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Company customer stats',
                    style: GudGideChromeText.sectionTitle(context),
                  ),
                  const SizedBox(height: 8),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final gap = 12.0;
                      final half = (constraints.maxWidth - gap) / 2;
                      return Wrap(
                        spacing: gap,
                        runSpacing: gap,
                        children: [
                          SizedBox(
                            width: half,
                            child: _CompanyKpiTile(
                              icon: GudgideIcon.personAdd,
                              accent: scheme.primary,
                              label: 'Registrations',
                              value: '${s.registrations}',
                              detail: 'All members',
                            ),
                          ),
                          SizedBox(
                            width: half,
                            child: _CompanyKpiTile(
                              icon: GudgideIcon.premium,
                              accent: GudGideColors.goldBright,
                              label: 'Plus',
                              value: '${s.plus}',
                              detail:
                                  '${(plusFrac * 100).round()}% of base',
                              trailing: _MiniRing(
                                value: plusFrac,
                                color: GudGideColors.goldBright,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: half,
                            child: _CompanyKpiTile(
                              icon: GudgideIcon.groups,
                              accent: GudGideColors.tertiary,
                              label: 'Free',
                              value: '${s.free}',
                              detail: 'Plan tier free',
                            ),
                          ),
                          SizedBox(
                            width: half,
                            child: _CompanyKpiTile(
                              icon: GudgideIcon.verified,
                              accent: GudGideColors.success,
                              label: 'Email verified',
                              value: '${s.emailVerified}',
                              detail:
                                  '${(verifiedFrac * 100).round()}% verified',
                              trailing: _MiniRing(
                                value: verifiedFrac,
                                color: GudGideColors.success,
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                ],
              );
            },
          ),
          CountryLaunchPanel(
            canViewPersonalDetails: canPii,
          ),
          AppSectionCard(
            title: canPii ? 'Find & filter' : 'Find & filter (ops-safe)',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _search,
                        decoration: InputDecoration(
                          hintText: canPii
                              ? 'email, name, or member code'
                              : 'Filter by code, corridor, or plan',
                          prefixIcon: const AppIcon(GudgideIcon.search),
                        ),
                        onSubmitted: (_) => _runEmailOpen(),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: canPii ? _runEmailOpen : null,
                      child: const Text('Open'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<_CustomerClassFilter>(
                  initialValue: _classFilter,
                  decoration: const InputDecoration(
                    labelText: 'Member class',
                    isDense: true,
                  ),
                  items: [
                    for (final f in _CustomerClassFilter.values)
                      DropdownMenuItem(
                        value: f,
                        child: Text(_classFilterLabel(f)),
                      ),
                  ],
                  onChanged: (v) {
                    if (v == null) return;
                    setState(() => _classFilter = v);
                  },
                ),
                const SizedBox(height: 12),
                SegmentedButton<_CustomerViewMode>(
                  segments: const [
                    ButtonSegment(
                      value: _CustomerViewMode.grid,
                      label: Text('Grid'),
                      icon: AppIcon(GudgideIcon.layers, size: 18),
                    ),
                    ButtonSegment(
                      value: _CustomerViewMode.list,
                      label: Text('List'),
                      icon: AppIcon(GudgideIcon.menu, size: 18),
                    ),
                  ],
                  selected: {_viewMode},
                  onSelectionChanged: (s) {
                    if (s.isEmpty) return;
                    setState(() => _viewMode = s.first);
                  },
                ),
              ],
            ),
          ),
          // Why: title on scaffold + individual summary cards (not one mega
          // AppSectionCard) so the list cannot paint an infinitely tall box.
          Text(
            'Customers',
            style: GudGideChromeText.sectionTitle(context),
          ),
          const SizedBox(height: 8),
          FutureBuilder<List<CustomerDirectoryRow>>(
            future: _directoryFuture,
            builder: (context, snap) {
              if (snap.hasError) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Text(
                    'Could not load customers: ${snap.error}',
                    style: TextStyle(color: scheme.error),
                  ),
                );
              }
              if (!snap.hasData) {
                return const SizedBox(
                  height: 72,
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final query = _search.text.trim().toLowerCase();
              final rows = _filterRows(snap.data!, query, canPii);
              if (rows.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Text(
                    'No customers match',
                    style: GudGideChromeText.description(context),
                  ),
                );
              }
              if (_viewMode == _CustomerViewMode.list) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Column(
                    children: [
                      for (final row in rows) ...[
                        _CustomerListTile(
                          row: row,
                          canViewPersonalDetails: canPii,
                          onTap: () => _openProfile(row.uid),
                        ),
                        const SizedBox(height: 8),
                      ],
                    ],
                  ),
                );
              }
              // Why: two vertical contact cards side-by-side from ~340px up
              // (phone landscape / large phones); single column only when cramped.
              return LayoutBuilder(
                builder: (context, constraints) {
                  final gap = 10.0;
                  final twoUp = constraints.maxWidth >= 340;
                  final cardWidth = twoUp
                      ? (constraints.maxWidth - gap) / 2
                      : constraints.maxWidth;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: [
                        for (final row in rows)
                          SizedBox(
                            width: cardWidth,
                            child: _CustomerSummaryCard(
                              row: row,
                              canViewPersonalDetails: canPii,
                              onTap: () => _openProfile(row.uid),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }
}

class _CustomerCompanyStats {
  const _CustomerCompanyStats({
    required this.registrations,
    required this.plus,
    required this.free,
    required this.emailVerified,
  });

  final int registrations;
  final int plus;
  final int free;
  final int emailVerified;
}

class _CompanyKpiTile extends StatelessWidget {
  const _CompanyKpiTile({
    required this.icon,
    required this.accent,
    required this.label,
    required this.value,
    required this.detail,
    this.trailing,
  });

  final GudgideIcon icon;
  final Color accent;
  final String label;
  final String value;
  final String detail;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: AppIcon(icon, size: 18, color: accent, forceSvg: true),
                ),
                const Spacer(),
                ?trailing,
              ],
            ),
            const SizedBox(height: 12),
            Text(
              value,
              style: textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              detail,
              style: GudGideChromeText.description(context),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniRing extends StatelessWidget {
  const _MiniRing({required this.value, required this.color});

  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final clamped = value.clamp(0.0, 1.0);
    return Semantics(
      label: 'Share of registrations',
      value: '${(clamped * 100).round()} percent',
      child: SizedBox(
        width: 36,
        height: 36,
        child: CircularProgressIndicator(
          value: clamped <= 0 ? 0.02 : clamped,
          strokeWidth: 4,
          strokeCap: StrokeCap.round,
          backgroundColor: scheme.surfaceContainerHighest,
          color: color,
        ),
      ),
    );
  }
}

/// Vertical contact card — avatar on top so two fit side-by-side on phones.
///
/// Why: Plan / Corridor / Identity / Status always render as a 2×2 key-stat
/// grid — humans never hunt for plan details or read machine ids as the title.
class _CustomerSummaryCard extends StatelessWidget {
  const _CustomerSummaryCard({
    required this.row,
    required this.canViewPersonalDetails,
    required this.onTap,
  });

  final CustomerDirectoryRow row;
  final bool canViewPersonalDetails;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final title = CustomerDisplay.title(
      canViewPersonalDetails: canViewPersonalDetails,
      uid: row.uid,
      fullLegalName: row.fullLegalName,
      email: row.email,
      planTier: row.planTier,
      corridor: row.corridor,
      pathway: row.pathway,
    );
    final subtitle = CustomerDisplay.subtitle(
      canViewPersonalDetails: canViewPersonalDetails,
      uid: row.uid,
      email: row.email,
      planTier: row.planTier,
      corridor: row.corridor,
      emailVerified: row.emailVerified,
    );
    final planLabel = CustomerDisplay.planLabel(row.planTier);
    final corridorLabel = CustomerDisplay.corridorLabel(row.corridor);
    final statusLabel =
        row.accountStatus.trim().isEmpty ? 'active' : row.accountStatus.trim();
    final identity = row.identityLevel.clamp(0, 100);

    return Material(
      color: scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              canViewPersonalDetails
                  ? ProfilePhotoAvatar(
                      photoUrl: row.profilePhotoUrl,
                      radius: 28,
                    )
                  : CircleAvatar(
                      radius: 28,
                      backgroundColor: scheme.surfaceContainerHighest,
                      child: AppIcon(
                        GudgideIcon.groups,
                        size: 22,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
              const SizedBox(height: 10),
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 10),
              // Why: always show all four key stats — Plan is never omitted.
              Row(
                children: [
                  Expanded(
                    child: _KeyMetric(
                      label: 'Plan',
                      value: planLabel,
                      emphasize: planLabel == 'Plus',
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _KeyMetric(
                      label: 'Corridor',
                      value: corridorLabel,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: _KeyMetric(
                      label: 'Identity',
                      value: '$identity%',
                      progress: identity / 100.0,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _KeyMetric(
                      label: 'Status',
                      value: statusLabel,
                    ),
                  ),
                ],
              ),
              if (row.emailVerified || row.banned) ...[
                const SizedBox(height: 10),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (row.emailVerified)
                      _ListTag(
                        label: 'Verified',
                        color: GudGideColors.success,
                      ),
                    if (row.banned)
                      _ListTag(
                        label: 'Banned',
                        color: scheme.error,
                      ),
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

/// Dense horizontal row for List view mode.
class _CustomerListTile extends StatelessWidget {
  const _CustomerListTile({
    required this.row,
    required this.canViewPersonalDetails,
    required this.onTap,
  });

  final CustomerDirectoryRow row;
  final bool canViewPersonalDetails;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final title = CustomerDisplay.title(
      canViewPersonalDetails: canViewPersonalDetails,
      uid: row.uid,
      fullLegalName: row.fullLegalName,
      email: row.email,
      planTier: row.planTier,
      corridor: row.corridor,
      pathway: row.pathway,
    );
    final planLabel = CustomerDisplay.planLabel(row.planTier);
    final corridorLabel = CustomerDisplay.corridorLabel(row.corridor);
    final statusLabel =
        row.accountStatus.trim().isEmpty ? 'active' : row.accountStatus.trim();
    // Why: list meta is human plan/corridor/identity/status — no opaque codes.
    final meta = [
      'Plan $planLabel',
      'Corridor $corridorLabel',
      'Identity ${row.identityLevel.clamp(0, 100)}%',
      'Status $statusLabel',
      if (row.emailVerified) 'Verified',
      if (row.banned) 'Banned',
    ].join(' · ');

    return Material(
      color: scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
          child: Row(
            children: [
              canViewPersonalDetails
                  ? ProfilePhotoAvatar(
                      photoUrl: row.profilePhotoUrl,
                      radius: 22,
                    )
                  : CircleAvatar(
                      radius: 22,
                      backgroundColor: scheme.surfaceContainerHighest,
                      child: AppIcon(
                        GudgideIcon.groups,
                        size: 18,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      meta,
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
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _KeyMetric extends StatelessWidget {
  const _KeyMetric({
    required this.label,
    required this.value,
    this.emphasize = false,
    this.progress,
  });

  final String label;
  final String value;
  final bool emphasize;
  final double? progress;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final accent =
        emphasize ? GudGideColors.goldBright : scheme.onSurface;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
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
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: accent,
              letterSpacing: -0.2,
            ),
          ),
          if (progress != null) ...[
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: progress!.clamp(0.0, 1.0),
                minHeight: 4,
                backgroundColor: scheme.surfaceContainerHighest,
                color: GudGideColors.goldBright,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ListTag extends StatelessWidget {
  const _ListTag({
    required this.label,
    this.color,
  });

  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = color ?? scheme.onSurfaceVariant;
    final bg = color != null
        ? color!.withValues(alpha: 0.12)
        : scheme.surface.withValues(alpha: 0.7);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: accent.withValues(alpha: 0.3)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: accent,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}
