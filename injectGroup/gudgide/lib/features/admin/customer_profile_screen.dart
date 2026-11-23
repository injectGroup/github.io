import 'package:flutter/material.dart';
import 'package:gudgide/core/customer_privacy.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/services/customer_directory_service.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/profile_photo_avatar.dart';

/// Staff-facing customer profile — role-scoped personal vs ops fields.
///
/// Why: Super admin sees full registration PII for support. Regular staff see
/// product/service stats only so App Store review and privacy expectations hold.
/// Layout uses a bento stats grid so ops health is scannable at a glance.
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

  /// Optional reason stamped on `getCustomerSafe` PII audit rows.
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
        title: Text(
          canPii ? 'Customer profile' : 'Customer ops profile',
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: FutureBuilder<CustomerServiceStats?>(
          future: _future,
          builder: (context, snap) {
            if (snap.hasError) {
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text('Could not load customer: ${snap.error}'),
                ],
              );
            }
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final stats = snap.data;
            if (stats == null) {
              return ListView(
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

  @override
  Widget build(BuildContext context) {
    final row = stats.row;
    final profile = stats.profile;
    final scheme = Theme.of(context).colorScheme;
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
    final identity = row.identityLevel.clamp(0, 100);
    final identityFrac = identity / 100.0;
    final planLabel = row.planTier == 'plus' ? 'Plus' : 'Free';
    final corridorLabel =
        row.corridor.isEmpty ? '—' : row.corridor.toUpperCase();
    final statusLabel =
        row.accountStatus.isEmpty ? 'active' : row.accountStatus;
    final openSafety =
        stats.openFlags + stats.openEscalations + stats.openFeedback;
    final registered = row.createdAt == null
        ? '—'
        : MaterialLocalizations.of(context).formatShortDate(row.createdAt!);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        AppSectionIntro(
          title: canViewPersonalDetails
              ? 'Full registration access'
              : 'Ops-safe view (App Store privacy)',
          child: Text(
            canViewPersonalDetails
                ? 'Super admin can see personal registration fields for support '
                    'overrides. Treat PII as confidential.'
                : 'Staff see service stats only — no email, phone, address, '
                    'government IDs, legal name, or photo. Ask a super admin when '
                    'personal contact detail is required.',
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
        ),
        const SizedBox(height: 12),
        _IdentityFocusCard(
          percent: identity,
          fraction: identityFrac,
        ),
        const SizedBox(height: 12),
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
                  child: _BentoStatTile(
                    icon: GudgideIcon.navWorkspace,
                    iconColor: GudGideColors.goldBright,
                    label: 'Workspace streak',
                    value: '${stats.workspaceStreak}',
                    detail: stats.workspaceFallingBehind
                        ? 'Falling behind'
                        : 'On track',
                    detailColor: stats.workspaceFallingBehind
                        ? scheme.error
                        : GudGideColors.success,
                    footer: Semantics(
                      label: 'Streak toward 7-day rhythm',
                      value: '${stats.workspaceStreak.clamp(0, 7)} of 7',
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: (stats.workspaceStreak / 7).clamp(0.0, 1.0),
                          minHeight: 8,
                          backgroundColor: scheme.surfaceContainerHighest,
                          color: GudGideColors.goldBright,
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: half,
                  child: _BentoStatTile(
                    icon: GudgideIcon.flag,
                    iconColor: scheme.error,
                    label: 'Open safety',
                    value: '$openSafety',
                    detail:
                        '${stats.openFlags} flags · ${stats.openEscalations} esc · ${stats.openFeedback} feedback',
                    footer: _MiniBars(
                      values: [
                        stats.openFlags.toDouble(),
                        stats.openEscalations.toDouble(),
                        stats.openFeedback.toDouble(),
                      ],
                      color: scheme.error,
                      max: (openSafety == 0 ? 1 : openSafety).toDouble(),
                    ),
                  ),
                ),
                SizedBox(
                  width: constraints.maxWidth,
                  child: _JourneyBentoCard(
                    activeStage: stats.journeyActiveStageId.isEmpty
                        ? '—'
                        : stats.journeyActiveStageId,
                    pathway: stats.journeyPathway.isEmpty
                        ? (row.pathway.isEmpty ? '—' : row.pathway)
                        : stats.journeyPathway,
                    readiness: stats.journeyReadiness.isEmpty
                        ? '—'
                        : stats.journeyReadiness,
                    identityFraction: identityFrac,
                    identityPercent: identity,
                  ),
                ),
                SizedBox(
                  width: half,
                  child: _BentoStatTile(
                    icon: GudgideIcon.premium,
                    iconColor: GudGideColors.goldBright,
                    label: 'Plan',
                    value: planLabel,
                    detail: row.emailVerified
                        ? 'Email verified'
                        : 'Email not verified',
                    detailColor: row.emailVerified
                        ? GudGideColors.success
                        : scheme.onSurfaceVariant,
                  ),
                ),
                SizedBox(
                  width: half,
                  child: _BentoStatTile(
                    icon: GudgideIcon.shield,
                    iconColor: GudGideColors.info,
                    label: 'Reputation',
                    value: '${stats.reputationPoints}',
                    detail: 'pts · ${row.banStrikes} strikes',
                    trailing: _ProgressRing(
                      value: identityFrac,
                      label: '$identity%',
                      size: 52,
                      strokeWidth: 5,
                      color: GudGideColors.info,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        if (canViewPersonalDetails) ...[
          AppSectionCard(
            title: 'Personal registration',
            child: Column(
              children: [
                _kv('Legal name', profile.fullLegalName),
                _kv('Email', profile.email),
                _kv('Email verified', profile.emailVerified ? 'Yes' : 'No'),
                _kv('Phone (UK)', profile.phoneUk),
                _kv('Phone (NG)', profile.phoneNg),
                _kv('Address (UK)', profile.ukFullAddress),
                _kv('Address (NG)', profile.ngFullAddress),
                _kv('NIN', profile.nin),
                _kv('Passport number', profile.passportNumber),
                _kv(
                  'UK ID',
                  [
                    if (profile.ukIdType != null) profile.ukIdType!.name,
                    if (profile.ukIdNumber.trim().isNotEmpty)
                      profile.ukIdNumber,
                  ].join(' · '),
                ),
              ],
            ),
          ),
        ],
        AppSectionCard(
          title: 'Account details',
          child: Column(
            children: [
              _kv('Member code', customerOpaqueCode(row.uid)),
              _kv('Corridor', corridorLabel),
              _kv('Pathway', row.pathway.isEmpty ? '—' : row.pathway),
              _kv(
                'Readiness',
                stats.journeyReadiness.isEmpty
                    ? (stats.readinessStage.isEmpty
                        ? '—'
                        : stats.readinessStage)
                    : stats.journeyReadiness,
              ),
              _kv('Account status', statusLabel),
              _kv('Banned', row.banned ? 'Yes' : 'No'),
              _kv('Registered', registered),
              _kv(
                'Open queues',
                '${stats.openFlags} flags · ${stats.openEscalations} esc · '
                    '${stats.openFeedback} feedback',
              ),
            ],
          ),
        ),
        if (stats.relocationProfile.isNotEmpty)
          AppSectionCard(
            title: 'Relocation briefing (Journey gaps)',
            child: Column(
              children: [
                for (final e in stats.relocationProfile.entries)
                  _kv(_relocationLabel(e.key), e.value),
              ],
            ),
          ),
      ],
    );
  }

  static String _relocationLabel(String key) {
    const labels = <String, String>{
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
    return labels[key] ?? key;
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
  });

  final String title;
  final String subtitle;
  final String planLabel;
  final String corridorLabel;
  final String statusLabel;
  final bool banned;
  final bool canViewPersonalDetails;
  final String photoUrl;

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
                        // Why: chrome description blends into scaffold; on this
                        // tonal card use onSurfaceVariant so dark mode stays legible.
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
                _TagChip(
                  label: planLabel,
                  emphasize: planLabel == 'Plus',
                ),
                _TagChip(label: corridorLabel),
                _TagChip(label: statusLabel),
                if (banned)
                  _TagChip(
                    label: 'Banned',
                    color: scheme.error,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _IdentityFocusCard extends StatelessWidget {
  const _IdentityFocusCard({
    required this.percent,
    required this.fraction,
  });

  final int percent;
  final double fraction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: scheme.surfaceContainerLowest,
      elevation: 0,
      shadowColor: GudGideColors.primary.withValues(alpha: 0.12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                _IconBadge(
                  icon: GudgideIcon.verifiedUser,
                  color: GudGideColors.goldBright,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Identity readiness',
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'Profile completion for corridor verification',
                        style: GudGideChromeText.description(context),
                      ),
                    ],
                  ),
                ),
                Text(
                  '$percent%',
                  style: textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: GudGideColors.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Semantics(
              label: 'Identity readiness',
              value: '$percent percent',
              child: ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: fraction.clamp(0.0, 1.0),
                  minHeight: 10,
                  backgroundColor: scheme.surfaceContainerHighest,
                  color: GudGideColors.goldBright,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _JourneyBentoCard extends StatelessWidget {
  const _JourneyBentoCard({
    required this.activeStage,
    required this.pathway,
    required this.readiness,
    required this.identityFraction,
    required this.identityPercent,
  });

  final String activeStage;
  final String pathway;
  final String readiness;
  final double identityFraction;
  final int identityPercent;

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
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _IconBadge(
                        icon: GudgideIcon.navJourney,
                        color: GudGideColors.tertiary,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Journey',
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    activeStage,
                    style: textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Active stage',
                    style: GudGideChromeText.description(context),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    pathway,
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    'Readiness · $readiness',
                    style: textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            _ProgressRing(
              value: identityFraction,
              label: '$identityPercent%',
              size: 72,
              strokeWidth: 7,
              color: GudGideColors.tertiary,
            ),
          ],
        ),
      ),
    );
  }
}

class _BentoStatTile extends StatelessWidget {
  const _BentoStatTile({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.detail,
    this.detailColor,
    this.footer,
    this.trailing,
  });

  final GudgideIcon icon;
  final Color iconColor;
  final String label;
  final String value;
  final String detail;
  final Color? detailColor;
  final Widget? footer;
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
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _IconBadge(icon: icon, color: iconColor),
                const Spacer(),
                ?trailing,
              ],
            ),
            const SizedBox(height: 14),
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
            const SizedBox(height: 4),
            Text(
              detail,
              style: textTheme.bodySmall?.copyWith(
                color: detailColor ?? scheme.onSurfaceVariant,
                height: 1.3,
              ),
            ),
            if (footer != null) ...[
              const SizedBox(height: 12),
              footer!,
            ],
          ],
        ),
      ),
    );
  }
}

class _IconBadge extends StatelessWidget {
  const _IconBadge({required this.icon, required this.color});

  final GudgideIcon icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
      ),
      alignment: Alignment.center,
      child: AppIcon(icon, size: 18, color: color, forceSvg: true),
    );
  }
}

class _TagChip extends StatelessWidget {
  const _TagChip({
    required this.label,
    this.emphasize = false,
    this.color,
  });

  final String label;
  final bool emphasize;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = color ??
        (emphasize ? GudGideColors.goldBright : scheme.onSurfaceVariant);
    final bg = color != null
        ? color!.withValues(alpha: 0.12)
        : emphasize
            ? GudGideColors.goldBright.withValues(alpha: 0.16)
            : scheme.surfaceContainerHighest.withValues(alpha: 0.55);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: accent,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}

/// Accessible determinate ring — center label is decorative; semantics on ring.
class _ProgressRing extends StatelessWidget {
  const _ProgressRing({
    required this.value,
    required this.label,
    required this.size,
    required this.strokeWidth,
    required this.color,
  });

  final double value;
  final String label;
  final double size;
  final double strokeWidth;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final clamped = value.clamp(0.0, 1.0);
    return Semantics(
      label: 'Progress',
      value: label,
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              width: size,
              height: size,
              child: CircularProgressIndicator(
                value: clamped <= 0 ? 0.02 : clamped,
                strokeWidth: strokeWidth,
                strokeCap: StrokeCap.round,
                backgroundColor: scheme.surfaceContainerHighest,
                color: color,
              ),
            ),
            ExcludeSemantics(
              child: Text(
                label,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact bars for at-a-glance comparison (real counts, not fake history).
class _MiniBars extends StatelessWidget {
  const _MiniBars({
    required this.values,
    required this.color,
    required this.max,
  });

  final List<double> values;
  final Color color;
  final double max;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ceiling = max <= 0 ? 1.0 : max;
    return SizedBox(
      height: 36,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < values.length; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: Container(
                height: (8 + (28 * (values[i] / ceiling))).clamp(8, 36),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.55 + (0.08 * (i % 3))),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: scheme.outlineVariant.withValues(alpha: 0.2),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
