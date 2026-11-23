import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:gudgide/services/admin_case_claim_service.dart';
import 'package:gudgide/services/moderation_flags_service.dart';
import 'package:gudgide/widgets/admin_member_label.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/top_notice.dart';

enum _CaseFilter { mine, unassigned, all }

/// Live Firestore moderationFlags queue for staff Safety tab.
class ModerationFlagsPanel extends StatefulWidget {
  const ModerationFlagsPanel({
    super.key,
    this.service,
    this.isSuperAdmin = false,
    this.canViewPersonalDetails = false,
  });

  final ModerationFlagsService? service;
  final bool isSuperAdmin;

  /// Contact/identity PII for member labels (not only superAdmin).
  final bool canViewPersonalDetails;

  @override
  State<ModerationFlagsPanel> createState() => _ModerationFlagsPanelState();
}

class _ModerationFlagsPanelState extends State<ModerationFlagsPanel> {
  late final ModerationFlagsService _service =
      widget.service ?? ModerationFlagsService();
  final _claim = AdminCaseClaimService();
  _CaseFilter _filter = _CaseFilter.unassigned;

  String? get _uid => FirebaseAuth.instance.currentUser?.uid;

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

  Future<void> _toggleClaim(StaffModerationFlag flag, {required bool claim}) async {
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
      _CaseFilter.mine =>
        items.where((f) => f.assignedToUid == uid).toList(),
      _CaseFilter.unassigned =>
        items.where((f) => f.assignedToUid.isEmpty).toList(),
      _CaseFilter.all => items,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppSectionCard(
      title: 'Moderation flags',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedButton<_CaseFilter>(
            segments: const [
              ButtonSegment(value: _CaseFilter.mine, label: Text('Mine')),
              ButtonSegment(
                value: _CaseFilter.unassigned,
                label: Text('Open'),
              ),
              ButtonSegment(value: _CaseFilter.all, label: Text('All')),
            ],
            selected: {_filter},
            onSelectionChanged: (s) => setState(() => _filter = s.first),
          ),
          const SizedBox(height: 12),
          StreamBuilder<List<StaffModerationFlag>>(
            stream: _service.watchOpen(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Text('Could not load flags: ${snapshot.error}');
              }
              if (!snapshot.hasData) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final items = _applyFilter(snapshot.data!);
              if (items.isEmpty) {
                return Text('No flags in this filter',
                    style: theme.textTheme.bodyMedium);
              }
              return Column(
                children: [
                  for (final f in items)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      isThreeLine: true,
                      title: Text(
                        [
                          f.reason.replaceAll('_', ' '),
                          if (f.strikeNumber != null) 'strike ${f.strikeNumber}',
                          if (f.stage != null) f.stage!,
                          if (f.needsStaffReview) 'needs review',
                          if (f.needsSuperAdminReview) 'super review',
                          if (f.assignedToUid.isNotEmpty) 'claimed',
                        ].join(' · '),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AdminMemberLabel(
                            userId: f.userId,
                            canViewPersonalDetails:
                                widget.canViewPersonalDetails ||
                                    widget.isSuperAdmin,
                            auditReason:
                                'Opened from moderation flag ${f.id}',
                          ),
                          if (f.roomId.isNotEmpty) Text('Room ${f.roomId}'),
                          Text(f.text),
                          if (f.createdAt != null)
                            Text(f.createdAt!.toIso8601String()),
                        ],
                      ),
                      trailing: Wrap(
                        spacing: 4,
                        children: [
                          if (f.assignedToUid.isEmpty ||
                              f.assignedToUid == _uid ||
                              widget.isSuperAdmin)
                            TextButton(
                              onPressed: () => _toggleClaim(
                                f,
                                claim: f.assignedToUid.isEmpty,
                              ),
                              child: Text(
                                f.assignedToUid.isEmpty ? 'Claim' : 'Unclaim',
                              ),
                            ),
                          TextButton(
                            onPressed: () => _close(f),
                            child: const Text('Close'),
                          ),
                          if (widget.isSuperAdmin && f.userId.isNotEmpty)
                            TextButton(
                              onPressed: () => _reinstate(f),
                              child: const Text('Reinstate'),
                            ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
