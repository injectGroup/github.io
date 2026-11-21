import 'package:flutter/material.dart';
import 'package:gudgide/core/customer_privacy.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/admin/customer_profile_screen.dart';
import 'package:gudgide/services/admin_member_directory.dart';
import 'package:gudgide/services/customer_directory_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/profile_photo_avatar.dart';

/// Admin Customers directory — company stats + tappable member rows.
class CustomersDirectoryPanel extends StatefulWidget {
  const CustomersDirectoryPanel({
    super.key,
    required this.canViewPersonalDetails,
    this.service,
    this.memberDirectory,
    this.initialOpenUid,
  });

  final bool canViewPersonalDetails;
  final CustomerDirectoryService? service;
  final AdminMemberDirectory? memberDirectory;

  /// When set (deep link), open this customer once after first frame.
  final String? initialOpenUid;

  @override
  State<CustomersDirectoryPanel> createState() =>
      _CustomersDirectoryPanelState();
}

class _CustomersDirectoryPanelState extends State<CustomersDirectoryPanel> {
  late final CustomerDirectoryService _service =
      widget.service ?? CustomerDirectoryService();
  late final AdminMemberDirectory _members =
      widget.memberDirectory ?? AdminMemberDirectory();
  final _search = TextEditingController();
  String? _openedDeepLinkUid;
  late Future<_CustomerCompanyStats> _statsFuture;

  @override
  void initState() {
    super.initState();
    _statsFuture = _loadStats();
    final openUid = widget.initialOpenUid?.trim();
    if (openUid != null && openUid.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _openedDeepLinkUid == openUid) return;
        _openedDeepLinkUid = openUid;
        _openProfile(openUid);
      });
    }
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
    setState(() => _statsFuture = _loadStats());
    await _statsFuture;
  }

  void _openProfile(String uid) {
    CustomerProfileScreen.open(
      context,
      uid: uid,
      canViewPersonalDetails: widget.canViewPersonalDetails,
      service: _service,
    );
  }

  Future<void> _runSearch() async {
    final q = _search.text.trim();
    if (q.isEmpty) return;
    if (!widget.canViewPersonalDetails) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Staff search is code/filter only. Email lookup is super-admin.',
          ),
        ),
      );
      return;
    }
    final row = await _service.byEmail(q);
    if (!mounted) return;
    if (row == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No customer with that email')),
      );
      return;
    }
    _openProfile(row.uid);
  }

  @override
  Widget build(BuildContext context) {
    final canPii = widget.canViewPersonalDetails;
    final query = _search.text.trim().toLowerCase();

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
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              return AppSectionCard(
                title: 'Company customer stats',
                child: Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    _StatChip(
                      label: 'Registrations',
                      value: '${s.registrations}',
                    ),
                    _StatChip(
                      label: 'Plus',
                      value: '${s.plus}',
                    ),
                    _StatChip(
                      label: 'Free',
                      value: '${s.free}',
                    ),
                    _StatChip(
                      label: 'Email verified',
                      value: '${s.emailVerified}',
                    ),
                  ],
                ),
              );
            },
          ),
          AppSectionCard(
            title: canPii ? 'Find by email' : 'Find (super-admin email only)',
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _search,
                    enabled: canPii,
                    decoration: InputDecoration(
                      hintText: canPii
                          ? 'customer@email.com'
                          : 'Staff: browse list · no email search',
                      prefixIcon: const AppIcon(GudgideIcon.search),
                    ),
                    onSubmitted: (_) => _runSearch(),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: canPii ? _runSearch : null,
                  child: const Text('Open'),
                ),
              ],
            ),
          ),
          AppSectionCard(
            title: 'Customer list',
            child: StreamBuilder<List<CustomerDirectoryRow>>(
              stream: _service.watchDirectory(limit: 50),
              builder: (context, snap) {
                if (snap.hasError) {
                  return Text('Could not load customers: ${snap.error}');
                }
                if (!snap.hasData) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                var rows = snap.data!;
                if (query.isNotEmpty) {
                  rows = rows.where((r) {
                    if (canPii) {
                      return r.email.contains(query) ||
                          r.fullLegalName.toLowerCase().contains(query) ||
                          r.opaqueCode().toLowerCase().contains(query);
                    }
                    return r.opaqueCode().toLowerCase().contains(query) ||
                        r.corridor.contains(query) ||
                        r.planTier.contains(query);
                  }).toList();
                }
                if (rows.isEmpty) {
                  return const Text('No customers match');
                }
                return Column(
                  children: [
                    for (final m in rows)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: canPii
                            ? ProfilePhotoAvatar(
                                photoUrl: m.profilePhotoUrl,
                                radius: 18,
                              )
                            : CircleAvatar(
                                radius: 18,
                                child: AppIcon(GudgideIcon.groups,
                                  size: 18,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                              ),
                        title: Text(
                          CustomerDisplay.title(
                            canViewPersonalDetails: canPii,
                            uid: m.uid,
                            fullLegalName: m.fullLegalName,
                            email: m.email,
                          ),
                        ),
                        subtitle: Text(
                          CustomerDisplay.subtitle(
                            canViewPersonalDetails: canPii,
                            uid: m.uid,
                            email: m.email,
                            planTier: m.planTier,
                            corridor: m.corridor,
                            emailVerified: m.emailVerified,
                          ),
                        ),
                        trailing: const AppIcon(GudgideIcon.chevronRight),
                        onTap: () => _openProfile(m.uid),
                      ),
                  ],
                );
              },
            ),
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

class _StatChip extends StatelessWidget {
  const _StatChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelSmall),
          Text(
            value,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}
