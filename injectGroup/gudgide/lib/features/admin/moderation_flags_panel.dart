import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/profile_change_policy.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/admin/admin_focus.dart';
import 'package:gudgide/features/admin/knowledge_hub_chrome.dart';
import 'package:gudgide/services/admin_case_claim_service.dart';
import 'package:gudgide/services/moderation_flags_service.dart';
import 'package:gudgide/widgets/admin_member_label.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/top_notice.dart';

enum _CaseFilter { mine, unassigned, all }

/// Live Firestore moderationFlags queue — hub chrome.
class ModerationFlagsPanel extends StatefulWidget {
  const ModerationFlagsPanel({
    super.key,
    this.service,
    this.isSuperAdmin = false,
    this.canViewPersonalDetails = false,
  });

  final ModerationFlagsService? service;
  final bool isSuperAdmin;
  final bool canViewPersonalDetails;

  @override
  State<ModerationFlagsPanel> createState() => _ModerationFlagsPanelState();
}

class _ModerationFlagsPanelState extends State<ModerationFlagsPanel> {
  late final ModerationFlagsService _service =
      widget.service ?? ModerationFlagsService();
  final _claim = AdminCaseClaimService();
  final _focusGate = AdminItemOpenGate();
  _CaseFilter _filter = _CaseFilter.unassigned;

  String? get _uid => FirebaseAuth.instance.currentUser?.uid;

  @override
  void initState() {
    super.initState();
    AdminItemFocus.pending.addListener(_onItemFocus);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onItemFocus());
  }

  @override
  void dispose() {
    AdminItemFocus.pending.removeListener(_onItemFocus);
    super.dispose();
  }

  void _onItemFocus() {
    _focusGate.accept(AdminItemKind.flag);
    // Why: focused flag may be claimed — switch to All so it is in the list.
    if (_focusGate.pendingId != null && _filter != _CaseFilter.all) {
      setState(() => _filter = _CaseFilter.all);
    } else if (_focusGate.pendingId != null) {
      setState(() {});
    }
  }

  Future<void> _close(StaffModerationFlag flag, {String note = ''}) async {
    final result = await _service.updateStatus(
      flagId: flag.id,
      status: 'closed',
      staffNote: note.isEmpty ? 'Reviewed in Admin' : note,
    );
    if (!mounted) return;
    TopNoticeMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result.ok ? 'Flag closed' : (result.message ?? 'Failed')),
      ),
    );
  }

  Future<void> _toggleClaim(
    StaffModerationFlag flag, {
    required bool claim,
  }) async {
    final result = await _claim.claim(
      collection: 'moderationFlags',
      caseId: flag.id,
      claim: claim,
    );
    if (!mounted) return;
    TopNoticeMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.ok
              ? (claim ? 'Claimed' : 'Unclaimed')
              : (result.message ?? 'Failed'),
        ),
      ),
    );
  }

  Future<void> _reinstate(StaffModerationFlag flag) async {
    if (!widget.isSuperAdmin) return;
    final result = await _service.reinstateMember(
      userId: flag.userId,
      banStrikes: 0,
      note: 'Reinstated from Admin Safety',
    );
    if (!mounted) return;
    TopNoticeMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.ok ? 'Member reinstated' : (result.message ?? 'Failed'),
        ),
      ),
    );
  }

  List<StaffModerationFlag> _applyFilter(List<StaffModerationFlag> items) {
    final uid = _uid ?? '';
    return switch (_filter) {
      _CaseFilter.mine => items.where((f) => f.assignedToUid == uid).toList(),
      _CaseFilter.unassigned =>
        items.where((f) => f.assignedToUid.isEmpty).toList(),
      _CaseFilter.all => items,
    };
  }

  String _title(StaffModerationFlag f) => [
        f.reason.replaceAll('_', ' '),
        if (f.strikeNumber != null) 'strike ${f.strikeNumber}',
      ].join(' · ');

  String _subtitle(StaffModerationFlag f) {
    final bits = <String>[
      if (f.stage != null) f.stage!,
      if (f.roomId.isNotEmpty) 'Room ${f.roomId}',
      if (f.needsStaffReview) 'needs review',
      if (f.needsSuperAdminReview) 'super review',
      if (f.assignedToUid.isNotEmpty) 'claimed',
      if (f.createdAt != null) ProfileChangePolicy.formatDate(f.createdAt!),
    ];
    final head = bits.join(' · ');
    final text = f.text.trim();
    if (text.isEmpty) return head;
    final clipped = text.length > 90 ? '${text.substring(0, 90).trim()}…' : text;
    return head.isEmpty ? clipped : '$head\n$clipped';
  }

  Future<void> _openDetail(StaffModerationFlag f) async {
    final canPii =
        widget.canViewPersonalDetails || widget.isSuperAdmin;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: false,
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _title(f),
                    style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 8),
                  AdminMemberLabel(
                    userId: f.userId,
                    canViewPersonalDetails: canPii,
                    auditReason: 'Opened from moderation flag ${f.id}',
                  ),
                  const SizedBox(height: 8),
                  Text(_subtitle(f), style: GudGideChromeText.description(ctx)),
                  const SizedBox(height: 12),
                  Text(f.text),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (f.assignedToUid.isEmpty ||
                          f.assignedToUid == _uid ||
                          widget.isSuperAdmin)
                        FilledButton.tonal(
                          onPressed: () async {
                            Navigator.pop(ctx);
                            await _toggleClaim(
                              f,
                              claim: f.assignedToUid.isEmpty,
                            );
                          },
                          child: Text(
                            f.assignedToUid.isEmpty ? 'Claim' : 'Unclaim',
                          ),
                        ),
                      FilledButton(
                        onPressed: () async {
                          Navigator.pop(ctx);
                          await _close(f);
                        },
                        child: const Text('Close'),
                      ),
                      if (widget.isSuperAdmin && f.userId.isNotEmpty)
                        TextButton(
                          onPressed: () async {
                            Navigator.pop(ctx);
                            await _reinstate(f);
                          },
                          child: const Text('Reinstate'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<StaffModerationFlag>>(
      stream: _service.watchOpen(),
      builder: (context, snapshot) {
        final all = snapshot.data ?? const <StaffModerationFlag>[];
        final uid = _uid ?? '';
        final mine = all.where((f) => f.assignedToUid == uid).length;
        final open = all.where((f) => f.assignedToUid.isEmpty).length;
        final needsReview = all.where((f) => f.needsStaffReview).length;
        final items = _applyFilter(all);
        final urgent = open > 0 || needsReview > 0;
        _focusGate.tryOpen<StaffModerationFlag>(
          items: all,
          idOf: (f) => f.id,
          open: _openDetail,
          mounted: () => mounted,
        );

        return ListView(
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            KnowledgeFocusCard(
              title: urgent
                  ? 'Priority: moderation flags'
                  : 'Moderation queue is clear',
              detail: urgent
                  ? '$open unassigned · $needsReview marked needs review. Claim before closing.'
                  : 'Contact leak and solicitation flags land here for staff review.',
              progress: all.isEmpty ? 1.0 : (mine / all.length).clamp(0.08, 0.95),
              progressLabel: '${all.length} open · $mine mine',
              urgent: urgent,
              onTap: () => setState(() => _filter = _CaseFilter.unassigned),
            ),
            const SizedBox(height: KnowledgeHubChrome.sectionGap),
            LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 560;
                final tileW = wide
                    ? (constraints.maxWidth - KnowledgeHubChrome.tileGap * 2) /
                        3
                    : (constraints.maxWidth - KnowledgeHubChrome.tileGap) / 2;
                return Wrap(
                  spacing: KnowledgeHubChrome.tileGap,
                  runSpacing: KnowledgeHubChrome.tileGap,
                  children: [
                    KnowledgeKpiTile(
                      width: tileW,
                      icon: GudgideIcon.flag,
                      label: 'Open',
                      value: '$open',
                      detail: 'Unassigned',
                      accent: urgent
                          ? Theme.of(context).colorScheme.error
                          : GudGideColors.success,
                      onTap: () =>
                          setState(() => _filter = _CaseFilter.unassigned),
                    ),
                    KnowledgeKpiTile(
                      width: tileW,
                      icon: GudgideIcon.verifiedUser,
                      label: 'Mine',
                      value: '$mine',
                      detail: 'Claimed by you',
                      accent: GudGideColors.primary,
                      onTap: () => setState(() => _filter = _CaseFilter.mine),
                    ),
                    KnowledgeKpiTile(
                      width: tileW,
                      icon: GudgideIcon.warning,
                      label: 'All open',
                      value: '${all.length}',
                      detail: '$needsReview need review',
                      accent: GudGideColors.goldBright,
                      onTap: () => setState(() => _filter = _CaseFilter.all),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: KnowledgeHubChrome.sectionGap),
            KnowledgeFilterBar(
              labels: [
                'Mine ($mine)',
                'Open ($open)',
                'All (${all.length})',
              ],
              selectedIndex: _CaseFilter.values.indexOf(_filter),
              onSelected: (i) =>
                  setState(() => _filter = _CaseFilter.values[i]),
            ),
            const SizedBox(height: 14),
            if (snapshot.hasError)
              AppSectionCard(
                title: 'Could not load',
                child: Text('${snapshot.error}'),
              )
            else if (!snapshot.hasData)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (items.isEmpty)
              const AppSectionCard(
                title: 'Nothing here',
                child: Text('No flags in this filter.'),
              )
            else
              for (final f in items)
                KnowledgeItemCard(
                  title: _title(f),
                  subtitle: _subtitle(f),
                  statusLabel: f.assignedToUid.isEmpty
                      ? 'Open'
                      : (f.assignedToUid == uid ? 'Mine' : 'Claimed'),
                  statusKind: f.needsStaffReview || f.assignedToUid.isEmpty
                      ? KnowledgeStatusKind.urgent
                      : KnowledgeStatusKind.inProgress,
                  openLabel: 'Review',
                  onOpen: () => _openDetail(f),
                ),
          ],
        );
      },
    );
  }
}
