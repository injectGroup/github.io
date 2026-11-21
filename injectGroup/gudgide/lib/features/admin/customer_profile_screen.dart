import 'package:flutter/material.dart';
import 'package:gudgide/core/customer_privacy.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/services/customer_directory_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/profile_photo_avatar.dart';

/// Staff-facing customer profile — role-scoped personal vs ops fields.
///
/// Why: Super admin sees full registration PII for support. Regular staff see
/// product/service stats only so App Store review and privacy expectations hold.
class CustomerProfileScreen extends StatefulWidget {
  const CustomerProfileScreen({
    super.key,
    required this.uid,
    required this.canViewPersonalDetails,
    this.service,
  });

  final String uid;
  final bool canViewPersonalDetails;
  final CustomerDirectoryService? service;

  static Future<void> open(
    BuildContext context, {
    required String uid,
    required bool canViewPersonalDetails,
    CustomerDirectoryService? service,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CustomerProfileScreen(
          uid: uid,
          canViewPersonalDetails: canViewPersonalDetails,
          service: service,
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
    _future = _service.loadServiceStats(widget.uid);
  }

  Future<void> _refresh() async {
    setState(() => _future = _service.loadServiceStats(widget.uid));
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
    final title = CustomerDisplay.title(
      canViewPersonalDetails: canViewPersonalDetails,
      uid: row.uid,
      fullLegalName: row.fullLegalName,
      email: row.email,
    );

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
        Material(
          color: Theme.of(context).colorScheme.surfaceContainerLowest,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: Theme.of(context)
                  .colorScheme
                  .outlineVariant
                  .withValues(alpha: 0.5),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            child: Row(
              children: [
                if (canViewPersonalDetails)
                  ProfilePhotoAvatar(
                    photoUrl: row.profilePhotoUrl,
                    radius: 28,
                  )
                else
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: Theme.of(context)
                        .colorScheme
                        .surfaceContainerHighest,
                    child: AppIcon(GudgideIcon.groups,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        CustomerDisplay.subtitle(
                          canViewPersonalDetails: canViewPersonalDetails,
                          uid: row.uid,
                          email: row.email,
                          planTier: row.planTier,
                          corridor: row.corridor,
                          emailVerified: row.emailVerified,
                        ),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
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
          title: 'Account & plan',
          child: Column(
            children: [
              _kv('Member code', customerOpaqueCode(row.uid)),
              _kv(
                'Plan',
                row.planTier == 'plus' ? 'Plus' : 'Free',
              ),
              _kv(
                'Email verified',
                row.emailVerified ? 'Yes' : 'No',
              ),
              _kv(
                'Corridor',
                row.corridor.isEmpty ? '—' : row.corridor.toUpperCase(),
              ),
              _kv('Pathway', row.pathway.isEmpty ? '—' : row.pathway),
              _kv('Identity level', '${row.identityLevel}%'),
              _kv(
                'Account status',
                row.accountStatus.isEmpty ? 'active' : row.accountStatus,
              ),
              _kv(
                'Registered',
                row.createdAt == null
                    ? '—'
                    : MaterialLocalizations.of(context).formatShortDate(
                        row.createdAt!,
                      ),
              ),
            ],
          ),
        ),
        AppSectionCard(
          title: 'Journey',
          child: Column(
            children: [
              _kv(
                'Active stage',
                stats.journeyActiveStageId.isEmpty
                    ? '—'
                    : stats.journeyActiveStageId,
              ),
              _kv(
                'Pathway',
                stats.journeyPathway.isEmpty ? '—' : stats.journeyPathway,
              ),
              _kv(
                'Readiness',
                stats.journeyReadiness.isEmpty ? '—' : stats.journeyReadiness,
              ),
            ],
          ),
        ),
        AppSectionCard(
          title: 'Workspace',
          child: Column(
            children: [
              _kv('Streak', '${stats.workspaceStreak}'),
              _kv(
                'Falling behind',
                stats.workspaceFallingBehind ? 'Yes' : 'No',
              ),
            ],
          ),
        ),
        AppSectionCard(
          title: 'Safety & trust',
          child: Column(
            children: [
              _kv('Banned', row.banned ? 'Yes' : 'No'),
              _kv('Strikes', '${row.banStrikes}'),
              _kv('Open flags', '${stats.openFlags}'),
              _kv('Open escalations', '${stats.openEscalations}'),
              _kv('Open feedback', '${stats.openFeedback}'),
              _kv('Reputation points', '${stats.reputationPoints}'),
            ],
          ),
        ),
      ],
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
