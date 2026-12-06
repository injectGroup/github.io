import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/profile_change_policy.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/admin/knowledge_hub_chrome.dart';
import 'package:gudgide/features/admin/staff_private_ai_screen.dart';
import 'package:gudgide/services/public_profile_service.dart';
import 'package:gudgide/services/staff_private_ai_inbox_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';

/// Admin Safety inbox of member Private AI threads staff have engaged.
///
/// Why separate from Chat → Private AI: that surface is the staff person’s own
/// guide. 1:1 support stays on `pai_{member}` via [StaffPrivateAiScreen].
class StaffPrivateAiInboxPanel extends StatefulWidget {
  const StaffPrivateAiInboxPanel({
    super.key,
    required this.session,
    this.service,
    this.profiles,
  });

  final SessionState session;
  final StaffPrivateAiInboxService? service;
  final PublicProfileService? profiles;

  @override
  State<StaffPrivateAiInboxPanel> createState() =>
      _StaffPrivateAiInboxPanelState();
}

class _StaffPrivateAiInboxPanelState extends State<StaffPrivateAiInboxPanel> {
  late final StaffPrivateAiInboxService _service =
      widget.service ?? StaffPrivateAiInboxService();
  late final PublicProfileService _profiles =
      widget.profiles ?? PublicProfileService();
  final Map<String, String> _names = {};

  Future<void> _ensureName(String uid) async {
    if (_names.containsKey(uid)) return;
    try {
      final profile = await _profiles.fetch(uid);
      final name = profile?.displayName.trim() ?? '';
      if (!mounted) return;
      setState(() {
        _names[uid] = name.isNotEmpty ? name : 'Member';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _names[uid] = 'Member');
    }
  }

  void _openThread(StaffPrivateAiInboxThread thread) {
    StaffPrivateAiScreen.open(
      context,
      memberUid: thread.ownerUid,
      session: widget.session,
      corridor: thread.corridor,
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<StaffPrivateAiInboxThread>>(
      stream: _service.watchEngaged(),
      builder: (context, snapshot) {
        final items = snapshot.data ?? const <StaffPrivateAiInboxThread>[];
        for (final t in items) {
          unawaited(_ensureName(t.ownerUid));
        }
        final awaiting = items.where((t) => t.awaitingStaff).length;
        final urgent = awaiting > 0;

        return ListView(
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            AppSectionIntro(
              title: 'Member Private AI',
              hideAfterFirstOpen: false,
              child: Text(
                '1:1 support lives here — not in your own Chat Private AI. '
                'Lounge and Journey replies stay in those rooms when the '
                'conversation is public.',
                style: GudGideChromeText.description(context),
              ),
            ),
            KnowledgeFocusCard(
              title: urgent
                  ? 'Members waiting on Private AI'
                  : 'Private AI inbox is quiet',
              detail: urgent
                  ? '$awaiting thread${awaiting == 1 ? '' : 's'} where the '
                      'member spoke last.'
                  : 'Engaged threads appear after you message a member’s '
                      'Private AI from Admin.',
              progress: urgent ? 0.25 : 1.0,
              progressLabel: '${items.length} engaged',
              urgent: urgent,
            ),
            const SizedBox(height: KnowledgeHubChrome.sectionGap),
            LayoutBuilder(
              builder: (context, constraints) {
                return KnowledgeKpiTile(
                  width: constraints.maxWidth,
                  icon: GudgideIcon.chat,
                  label: 'Engaged threads',
                  value: '${items.length}',
                  detail: urgent ? '$awaiting awaiting reply' : 'Staff engaged',
                  accent: urgent
                      ? Theme.of(context).colorScheme.error
                      : GudGideColors.success,
                  onTap: () {},
                );
              },
            ),
            const SizedBox(height: KnowledgeHubChrome.sectionGap),
            if (snapshot.hasError)
              AppSectionCard(
                title: 'Could not load',
                child: Text(
                  'Private AI inbox needs the chatRooms index. '
                  '${snapshot.error}',
                ),
              )
            else if (!snapshot.hasData)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (items.isEmpty)
              const AppSectionCard(
                title: 'No engaged threads',
                child: Text(
                  'Open a customer → Private AI and send a team reply. '
                  'That thread will land here for follow-up.',
                ),
              )
            else
              for (final thread in items)
                KnowledgeItemCard(
                  title: _names[thread.ownerUid] ?? 'Member',
                  subtitle: [
                    thread.awaitingStaff
                        ? 'Member replied — open to answer'
                        : 'Team last spoke',
                    if (thread.lastMessageAt != null)
                      ProfileChangePolicy.formatDate(thread.lastMessageAt!),
                    thread.corridor,
                  ].join(' · '),
                  statusLabel:
                      thread.awaitingStaff ? 'Needs reply' : 'Engaged',
                  statusKind: thread.awaitingStaff
                      ? KnowledgeStatusKind.urgent
                      : KnowledgeStatusKind.inProgress,
                  openLabel: 'Open chat',
                  onOpen: () => _openThread(thread),
                ),
          ],
        );
      },
    );
  }
}
