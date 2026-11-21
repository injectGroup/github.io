import 'package:flutter/material.dart';
import 'package:gudgide/services/moderation_flags_service.dart';
import 'package:gudgide/widgets/admin_member_label.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// Live Firestore moderationFlags queue for staff Safety tab.
class ModerationFlagsPanel extends StatefulWidget {
  const ModerationFlagsPanel({
    super.key,
    this.service,
    this.isSuperAdmin = false,
  });

  final ModerationFlagsService? service;
  final bool isSuperAdmin;

  @override
  State<ModerationFlagsPanel> createState() => _ModerationFlagsPanelState();
}

class _ModerationFlagsPanelState extends State<ModerationFlagsPanel> {
  late final ModerationFlagsService _service =
      widget.service ?? ModerationFlagsService();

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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppSectionCard(
      title: 'Moderation flags',
      child: StreamBuilder<List<StaffModerationFlag>>(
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
          final items = snapshot.data!;
          if (items.isEmpty) {
            return Text('No open flags', style: theme.textTheme.bodyMedium);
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
                    ].join(' · '),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AdminMemberLabel(
                        userId: f.userId,
                        canViewPersonalDetails: widget.isSuperAdmin,
                      ),
                      if (f.roomId.isNotEmpty)
                        Text('Room ${f.roomId}'),
                      Text(f.text),
                      if (f.createdAt != null)
                        Text(f.createdAt!.toIso8601String()),
                    ],
                  ),
                  trailing: Wrap(
                    spacing: 4,
                    children: [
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
    );
  }
}
